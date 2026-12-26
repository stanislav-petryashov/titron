import Foundation
import TitronCore
import llama

/// Translate Gemma 4 Sub in llama.cpp. Runs on its own queue: a prompt can take 100 ms, too long for a shared thread.
public actor LlamaTranslator: Translator {
    public enum Failure: Error { case cannotLoad(String), cannotRun, closed }

    /// Measured: next to the phrase or as one general rule the terms are kept half as often.
    private static func task(_ terms: [String], into language: Language) -> String {
        """
        TASK: Translate English subtitles into \(language.nameInPrompt).
        RULES: write numbers as digits\(terms.isEmpty ? "" : "; keep these terms in English: " + terms.joined(separator: ", ")).
        STYLE: neutral.
        Translate only CURRENT_SOURCE. PREVIOUS_SOURCE and PREVIOUS_TRANSLATION are context only. Preserve meaning, tone, slang, profanity, uncertainty, repetitions and incomplete speech. Return only the final translation without labels or commentary.
        """
    }
    private let queue = DispatchSerialQueue(label: "titron.translator", qos: .userInitiated)
    nonisolated public var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }
    private let file: URL
    /// nil while the translator rests.
    private var engine: Engine?
    /// What the model's cache holds. The task and the previous phrases repeat from request to request, so their part is kept.
    private var cached: [llama_token] = []
    private var closed = false
    private var terms = Terms([])
    private var language = Language.russian

    /// Reads gigabytes, so never on the caller's actor.
    @concurrent public static func load(_ file: URL) async throws -> LlamaTranslator {
        let translator = try LlamaTranslator(file: file)
        do {
            for _ in 0..<3 { _ = try await translator.translate("Warm up the model before the first phrase.", after: [], fixed: "") }
        } catch {
            await translator.close()
            throw error
        }
        return translator
    }

    private init(file: URL) throws {
        self.file = file
        engine = try Engine(file)
    }

    /// Gives the memory back. The next `wake` or `translate` reads the model again.
    public func rest() {
        engine?.free()
        (engine, cached) = (nil, [])
    }

    /// Reads the model now, so that the first phrase does not wait for it.
    public func wake() throws { _ = try awake() }

    private func awake() throws -> Engine {
        if closed { throw Failure.closed }
        let engine = try engine ?? Engine(file)
        self.engine = engine
        return engine
    }

    public func keep(_ terms: Terms) { self.terms = terms }

    /// From the next request on. Its previous phrases must be in this language too.
    public func translate(into language: Language) { self.language = language }

    /// Must be the last call, before the process exits: llama.cpp aborts in `exit` while a model still holds GPU memory.
    public func close() {
        closed = true
        rest()
    }

    public func translate(_ text: String, after previous: [Exchange], fixed: String) throws -> String {
        let engine = try awake()
        let lines = { (part: KeyPath<Exchange, String>) in previous.map { $0[keyPath: part] }.joined(separator: "\n") }
        let earlier = previous.isEmpty ? "" : "[PREVIOUS_SOURCE]\n\(lines(\.english))\n\n[PREVIOUS_TRANSLATION]\n\(lines(\.translation))\n\n"
        let prompt = tokens(engine, "<bos><|turn>system\n\(Self.task(terms.names(in: text), into: language))<turn|>\n<|turn>user\n\(earlier)[CURRENT_SOURCE]\n\(text)<turn|>\n<|turn>model\n\(fixed)")
        let same = min(zip(prompt, cached).prefix { $0 == $1 }.count, prompt.count - 1)
        if llama_memory_seq_rm(llama_get_memory(engine.context), 0, llama_pos(same), -1) { cached.removeSubrange(same...) } else { forget(engine) }
        try feed(engine, prompt[cached.count...])
        var bytes: [UInt8] = [], count = 0
        while count < 24 + text.count / 2 {
            let token = llama_sampler_sample(engine.sampler, engine.context, -1)
            if llama_vocab_is_eog(engine.vocab, token) { break }
            try Task.checkCancellation()
            bytes += piece(engine, token)
            count += 1
            try feed(engine, [token])
        }
        // With context a model sometimes adds a note in brackets that nobody said.
        let all = fixed + String(decoding: bytes, as: UTF8.self), said = text.contains("(") ? all : all.replacing(/\s*\([^)]*\)?/, with: "")
        let answer = said.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return answer.isEmpty && !previous.isEmpty ? try translate(text, after: [], fixed: "") : answer
    }

    private func forget(_ engine: Engine) {
        llama_memory_clear(llama_get_memory(engine.context), true)
        cached = []
    }

    private func feed(_ engine: Engine, _ tokens: ArraySlice<llama_token>) throws {
        let batch = engine.batch
        llama_batch_ext_clear(batch)
        for (offset, token) in tokens.enumerated() {
            let index = llama_batch_ext_add_token(batch, 0, token)
            var position = llama_pos(cached.count + offset)
            guard index >= 0, llama_batch_ext_set_pos(batch, index, &position), llama_batch_ext_set_output_logits(batch, index, offset == tokens.count - 1) else { throw Failure.cannotRun }
        }
        guard llama_process(engine.context, LLAMA_PROCESS_TYPE_DECODE, batch) == 0 else {
            forget(engine)
            throw Failure.cannotRun
        }
        cached += tokens
    }

    private func tokens(_ engine: Engine, _ text: String) -> [llama_token] {
        var result = [llama_token](repeating: 0, count: text.utf8.count)
        let count = llama_tokenize(engine.vocab, text, Int32(text.utf8.count), &result, Int32(result.count), false, true)
        return Array(result.prefix(Int(count)))
    }

    private func piece(_ engine: Engine, _ token: llama_token) -> [UInt8] {
        var buffer = [CChar](repeating: 0, count: 256)
        let count = llama_token_to_piece(engine.vocab, token, &buffer, Int32(buffer.count), 0, false)
        return buffer.prefix(max(0, Int(count))).map(UInt8.init(bitPattern:))
    }

    private struct Engine {
        let model: OpaquePointer, vocab: OpaquePointer, context: OpaquePointer, batch: OpaquePointer, sampler: UnsafeMutablePointer<llama_sampler>

        init(_ file: URL) throws {
            llama_log_set({ _, _, _ in }, nil)
            guard let model = llama_model_load_from_file(file.path, llama_model_default_params()) else { throw Failure.cannotLoad(file.path) }
            var settings = llama_context_default_params()
            settings.n_ctx = 2048  // A phrase lasts at most 10 s, so the task, four phrases and the answer take about 700 tokens.
            settings.n_batch = settings.n_ctx
            guard let context = llama_init_from_model(model, settings) else {
                llama_model_free(model)
                throw Failure.cannotLoad(file.path)
            }
            self.model = model
            self.context = context
            vocab = llama_model_get_vocab(model)
            batch = llama_batch_ext_init(context)
            sampler = llama_sampler_init_greedy()
        }

        func free() {
            llama_sampler_free(sampler)
            llama_batch_ext_free(batch)
            llama_free(context)
            llama_model_free(model)
        }
    }
}
