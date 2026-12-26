extension Terms {
    /// Names and words that IT people say in English, one per line. `benchmarks/stage05/scripts/terms.py` reads this file.
    public static let builtIn = """
        Active Directory
        Airflow
        Akamai
        AKS
        ALB
        Alertmanager
        Alibaba Cloud
        Amazon Athena
        Amazon Aurora
        Angular
        Ansible
        Antrea
        Apache
        API
        API Gateway
        API server
        APM
        ApplicationSet
        Argo CD
        Argo Rollouts
        Argo Workflows
        Artifactory
        Atlantis
        AWS
        AWS Glue
        Azure
        Azure DevOps
        Azure Functions
        Azure Pipelines
        Backblaze
        Bash
        Bazel
        Bedrock
        Bicep
        BigQuery
        Bigtable
        Bitbucket
        Blackbox Exporter
        Blob Storage
        BuildKit
        Buildkite
        Buildpacks
        Buildx
        cAdvisor
        Calico
        CDN
        Ceph
        cert-manager
        ChatGPT
        CI/CD
        CI/CD pipeline
        Cilium
        CircleCI
        Citrix
        Claude Code
        CLI
        ClickHouse
        ClickHouse Keeper
        Cloud Run
        Cloud SQL
        cloud-controller-manager
        Cloudflare
        CloudFormation
        CloudFront
        CloudTrail
        CloudWatch
        Cluster API
        Cluster Autoscaler
        ClusterIP
        ClusterRole
        ClusterRoleBinding
        CNI
        Codex
        Cognito
        Compute Engine
        ConfigMap
        Confluence
        containerd
        Copilot
        CoreDNS
        CoreWeave
        Cortex
        Cosign
        Cosmos DB
        CPU
        CQRS
        CRD
        CRI
        cri-dockerd
        CRI-O
        CronJob
        Crossplane
        crun
        CSI
        CSS
        DaemonSet
        Dagger
        DAST
        Databricks
        Datadog
        Dataflow
        Dependabot
        DevOps
        DigitalOcean
        Django
        DNS
        Docker
        Docker Compose
        Docker Hub
        Dockerfile
        dockershim
        Drone CI
        DynamoDB
        Dynatrace
        eBPF
        EBS
        EC2
        ECR
        ECS
        EDR
        EFS
        EKS
        Elastic APM
        Elastic Beanstalk
        ElastiCache
        Elasticsearch
        ELK
        EMR
        EndpointSlice
        Entra ID
        Envoy
        Equinix
        ESXi
        etcd
        Ethernet
        ETL
        EventBridge
        External Secrets
        ExternalDNS
        Fargate
        FastAPI
        Fastly
        Figma
        Filebeat
        Firebase
        Firestore
        Flannel
        Flink
        Fluent Bit
        Fluentd
        Flux CD
        Fly.io
        Gatekeeper
        Gateway API
        GCP
        GHCR
        Git
        GitHub
        GitHub Actions
        GitLab
        GitLab CI
        GitLab Runner
        GitOps
        GKE
        Golang
        Google Cloud
        GPU
        Gradle
        Grafana
        Grafana Loki
        Grafana Mimir
        Grafana Tempo
        GraphQL
        Graviton
        Graylog
        Groovy
        gRPC
        gVisor
        Hadoop
        HAProxy
        Harbor
        HashiCorp
        Helm
        Helm chart
        Heroku
        Hetzner
        Honeycomb
        Hono
        HPA
        HTML
        HTTP
        HTTPRoute
        Hugging Face
        IaC
        IAM
        IBM Cloud
        InfluxDB
        IngressClass
        Istio
        Jaeger
        Java
        JavaScript
        Jenkins
        Jenkinsfile
        Jira
        JSON
        JWT
        k3s
        K8s
        k9s
        Kafka
        Kaniko
        Karpenter
        Kata Containers
        KEDA
        Key Vault
        Kibana
        Kinesis
        KMS
        Knative
        Kotlin
        kube-apiserver
        kube-controller-manager
        Kube-OVN
        kube-proxy
        kube-router
        kube-scheduler
        kube-state-metrics
        kubeadm
        kubeconfig
        kubectl
        kubelet
        Kubernetes
        KubeVirt
        Kustomize
        Kyverno
        Lambda
        LangChain
        LimitRange
        Linkerd
        Linode
        Linux
        LLM
        LogQL
        LogsQL
        Logstash
        Loki
        Longhorn
        Makefile
        Maven
        MCP
        MDR
        Memcached
        MetalLB
        metrics-server
        MetricsQL
        Mimir
        minikube
        MongoDB
        MSK
        MTTD
        MTTR
        Multus
        MVP
        MySQL
        Nagios
        NetApp
        Netdata
        Netlify
        NetworkPolicy
        New Relic
        Next.js
        Nexus
        NGINX
        NLB
        Node.js
        node_exporter
        NodePort
        NoSQL
        npm
        OAuth
        OCI
        OPA
        OpenAI
        OpenEBS
        OpenSearch
        OpenShift
        OpenStack
        OpenTelemetry
        OpenTofu
        OpenVPN
        Opsgenie
        Oracle Cloud
        OTel
        OTLP
        OVH
        P95
        P99
        Packer
        PagerDuty
        PDB
        PersistentVolume
        PersistentVolumeClaim
        PHP
        PHP-FPM
        PKI
        pnpm
        PodDisruptionBudget
        Podman
        Postgres
        PostgreSQL
        PowerShell
        PriorityClass
        Prometheus
        PromQL
        Proxmox
        Pub/Sub
        Pulumi
        Puppet
        Pushgateway
        PV
        PVC
        Pyroscope
        Python
        PyTorch
        QPS
        RabbitMQ
        RAG
        Rancher
        RBAC
        RCA
        RDS
        React
        Redis
        Redshift
        Renovate
        ResourceQuota
        RoleBinding
        Rook
        Route 53
        RPS
        Ruby on Rails
        runc
        Rust
        S3
        SageMaker
        SaltStack
        SAN
        SAST
        SBOM
        Scala
        Scaleway
        SDK
        Secrets Manager
        Selectel
        Semgrep
        Sentry
        ServiceAccount
        SLA
        SLI
        SLO
        Snowflake
        SNS
        Snyk
        SonarQube
        Spanner
        Spark
        Spinnaker
        Splunk
        Spring Boot
        SQL
        SQLite
        SQS
        SRE
        SSD
        SSO
        StatefulSet
        Step Functions
        StorageClass
        Supabase
        Talos
        TeamCity
        Tekton
        Telegraf
        Teleport
        Tempo
        TensorFlow
        Terraform
        Thanos
        TLS
        Traefik
        Travis CI
        Trivy
        TypeScript
        Ubuntu
        Unraid
        Uptime Kuma
        Vagrant
        Vault
        Velero
        Vercel
        Vertex AI
        VictoriaLogs
        VictoriaMetrics
        VK Cloud
        VM
        vmagent
        vmalert
        VMware
        VolumeSnapshot
        VPA
        VPC
        VPN
        VS Code
        vSphere
        Vultr
        Weave Net
        Werf
        YAML
        Yandex Cloud
        Zabbix
        Zipkin
        ZooKeeper
        action item
        admission controller
        admission webhook
        alert fatigue
        alert rule
        anti-affinity
        availability zone
        backpressure
        bare metal
        blue-green deployment
        build cache
        burn rate
        callback
        canary release
        cherry-pick
        code coverage
        code review
        cold start
        continuous deployment
        control plane
        controller manager
        custom resource
        data lake
        data pipeline
        data plane
        data warehouse
        deadlock
        deployment
        design doc
        distributed tracing
        downtime
        drift detection
        dry run
        egress
        embedding
        end-to-end test
        endpoint
        error budget
        escalation policy
        event sourcing
        event-driven
        eventual consistency
        exporter
        failover
        feature branch
        feature flag
        finalizer
        fine-tuning
        flaky test
        force push
        golden signals
        goroutine
        health check
        high cardinality
        hotfix
        image tag
        inference
        ingress
        init container
        label selector
        latency
        liveness probe
        load balancer
        merge queue
        merge request
        middleware
        monorepo
        multi-arch
        multi-cloud
        multi-stage build
        mutex
        namespace
        node
        node affinity
        node pool
        node selector
        observability
        on-call
        open source
        pod
        postmortem
        progressive delivery
        proof of concept
        pull request
        quality gate
        race condition
        rate limit
        rate limiting
        readiness probe
        rebase
        recording rule
        replica set
        roadmap
        rollback
        rolling update
        rollout
        root cause analysis
        runbook
        runtime
        scrape interval
        security group
        self-hosted
        self-hosted runner
        semantic versioning
        serverless
        service discovery
        service mesh
        sidecar
        single point of failure
        smoke test
        spot instance
        squash merge
        staging
        startup probe
        structured logging
        synthetic monitoring
        system design
        taint
        throttling
        throughput
        toleration
        trace ID
        trade-off
        trunk-based development
        uptime
        webhook
        worker node
        """.split(separator: "\n").map(String.init)
}
