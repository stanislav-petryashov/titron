<div align="center">

<img src="docs/images/icon.png" width="112" alt="">

# Titron

**Tradução em tempo real com IA, em legendas para Mac**

Legendas em português para a fala em inglês, grátis e no seu Mac.<br>
As redes neurais funcionam no próprio Mac, e o som não é enviado a lugar nenhum.

[English](README.md) | [Español](README.es.md) | Português | [Русский](README.ru.md)

**[Baixar para macOS](../../releases/latest)** | [titron.app](https://titron.app/pt/)

<img src="docs/images/call-pt.webp" width="860" alt="Uma chamada em grupo e, abaixo dela, a janela de legendas: duas frases em português com o texto em inglês embaixo de cada uma">

</div>

O Titron ouve o som do Mac e mostra a tradução sobre as outras janelas enquanto a pessoa ainda está falando. Serve qualquer app com som: Zoom, Teams, Meet, um navegador ou um reprodutor de vídeo.

## Por que o Titron

- **Grátis.** Sem assinatura, sem conta, sem anúncios e de código aberto.
- **Tudo no seu Mac.** Nenhum bot entra na chamada. Depois que as redes neurais são baixadas, a tradução funciona sem internet.
- **Rápido.** A tradução aparece de 0,6 a 0,7 s depois de cada palavra, e a versão final, 0,9 s depois do fim da frase. [Medições](docs/BENCHMARKS.md)
- **Redes neurais escolhidas com base em medições.** Comparamos 12 modelos de reconhecimento de fala e 13 de tradução e escolhemos por precisão, velocidade, memória e licença. [Todos os modelos](docs/MODELS.md)
- **Distingue as vozes.** Quando você salva as transcrições, cada pessoa tem uma linha da sua própria cor.
- **Pode ficar sempre ativado.** Depois de 5 minutos sem fala, o Titron libera memória: ocupa menos de 1 GB em vez de 6. Na frase seguinte, a tradução continua sozinha.
- **Os termos ficam em inglês.** Redis continua sendo Redis, e você pode mudar a lista.

## Três formas de usar

### Uma chamada de trabalho

<img src="docs/images/column-pt.webp" width="400" alt="Legendas em coluna: frases em português com o inglês embaixo de cada uma e uma linha colorida para cada voz">

Você vê o que foi dito e onde uma pessoa para e outra começa. A conversa pode ser salva em um arquivo de texto, junto com as suas próprias palavras.

### Uma entrevista técnica

<img src="docs/images/interview-pt.webp" width="720" alt="O código à esquerda, o entrevistador à direita e, abaixo dele, as perguntas em português">

A pergunta em inglês fica embaixo da tradução, então é fácil conferir se você entendeu bem. O Titron só traduz e não sugere respostas. Se as regras da entrevista exigirem, avise que você usa legendas.

### Filmes, vídeos e aulas

<img src="docs/images/film-pt.webp" width="720" alt="Um filme em tela cheia com as legendas sobre a imagem">

As legendas ficam sobre um vídeo em tela cheia, mesmo que ele não tenha legendas próprias. Role para ler o que você perdeu.

A chamada no início da página, a entrevista e o filme são desenhos; as outras imagens são reais.

## Como fica

<table>
<tr>
<td><img src="docs/images/bar-pt.webp" alt="Legendas em barra: frases em português e uma linha em inglês"><br><br>As legendas são uma barra na parte de baixo ou uma coluna na lateral. Na última frase, as palavras cinza ainda mudam e as brancas já são quase definitivas.</td>
<td width="42%"><img src="docs/images/settings-pt.webp" alt="Os ajustes: o idioma, o modelo de tradução, os termos e as transcrições"></td>
</tr>
</table>

## Instalação

Você precisa de um Mac com chip da Apple (M1 ou mais recente), macOS 26 ou mais recente, 16 GB de memória e até 5,6 GB no disco.

1. Baixe o DMG da [versão mais recente](../../releases/latest), abra-o e arraste o Titron para Aplicativos.
2. Abra o Titron. O macOS vai bloquear a abertura, porque o app não é autenticado pela Apple.
3. Abra os Ajustes do Sistema, entre em “Privacidade e Segurança”, role para baixo e clique em “Abrir Mesmo Assim”.
4. Na janela do Titron, confira o idioma da tradução e clique em “Baixar”. Quando os modelos (as redes neurais) estiverem prontos, a tradução começará sozinha.
5. Permita a gravação de áudio quando o macOS pedir.

O Titron fica na barra de menus e não tem ícone no Dock. Ele procura as versões novas sozinho e só as baixa quando você clica.

## Uso

- <kbd>⌃</kbd><kbd>⌘</kbd><kbd>M</kbd> ativa e desativa a tradução em qualquer app.
- A janela de legendas pode ser movida, redimensionada e rolada. Um clique com o botão direito abre o menu.
- **“Som dos Apps”** no menu: desmarque os que você não quer traduzir, por exemplo, um reprodutor de música.
- **“Salvar Transcrições”** no menu: os arquivos ficam na pasta `Titron`, dentro da sua pasta pessoal. **“Incluir Suas Palavras”** nos ajustes acrescenta o que você diz ao microfone. Peça permissão aos outros antes de salvar o que eles dizem.

## Bom saber

- O Titron só traduz do inglês, para o português do Brasil, o espanhol ou o russo, e só em texto. O idioma é escolhido nos ajustes, e mudá-lo não exige outro download.
- A interface está em português do Brasil, inglês, espanhol e russo. O macOS a escolhe de acordo com o idioma do sistema.
- A tradução pode errar em nomes, números e quando duas pessoas falam ao mesmo tempo. Confira o que é importante.
- A janela de legendas não aparece quando você compartilha a tela; o menu e os ajustes aparecem. Confira antes no seu app de chamadas.

## Privacidade

O som fica na memória do Mac. O texto só vai para o disco se você ativou as transcrições. O Titron usa a rede para baixar os modelos do Hugging Face e para procurar uma versão nova no GitHub uma vez por dia.

## Remoção

Encerre o Titron e apague-o de Aplicativos. Os modelos ficam em `~/Library/Application Support/Titron` e as transcrições, em `~/Titron`.

## Para desenvolvedores

[Compilação](docs/BUILD.md), [arquitetura](docs/ARCHITECTURE.md), [medições](docs/BENCHMARKS.md), [modelos e suas licenças](docs/MODELS.md). Os documentos estão em inglês.

Relate erros em [Issues](../../issues), sem palavras de conversas reais. O Titron é distribuído com a licença [GNU AGPL 3.0](LICENSE).
