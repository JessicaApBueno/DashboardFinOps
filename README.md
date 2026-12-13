# Dashboard FinOps | AWS Cost & Usage Analytics

![FOCUS](https://img.shields.io/badge/FOCUS-v1.0-005A9C)
![Google Cloud](https://img.shields.io/badge/Google_Cloud-BigQuery-4285F4)
![Looker Studio](https://img.shields.io/badge/BI-Looker_Studio-34A853)
![AWS](https://img.shields.io/badge/Cloud-AWS-FF9900)

## 1. Visão geral

Dashboard de análise financeira de custos em nuvem, desenvolvido com BigQuery e Looker Studio a partir de uma amostra de dados AWS disponibilizada pela FinOps Foundation no padrão **FinOps Open Cost and Usage Specification (FOCUS) v1.0**.

O projeto demonstra como transformar dados de faturamento e consumo em informações acionáveis para FinOps, apoiando a visibilidade financeira, a alocação de custos, a governança e a tomada de decisão.

## 2. Objetivos de negócio

- Acompanhar o custo faturado de uso e o faturamento líquido.
- Evidenciar o impacto dos créditos no desembolso financeiro.
- Identificar concentrações de custos por serviço e subconta.
- Mensurar a cobertura financeira de tags.
- Priorizar ações de governança e acompanhamento orçamentário.
- Traduzir indicadores financeiros em recomendações para stakeholders.

## 3. Fonte de dados e arquitetura

| Característica | Descrição |
|---|---|
| Fonte | Amostra pública FOCUS da FinOps Foundation |
| Versão | FOCUS v1.0 |
| Provedor analisado | AWS |
| Registros | 94.351 |
| Moeda | USD |
| Processamento | BigQuery / GoogleSQL |
| Visualização | Looker Studio |
| Natureza | Projeto educacional e de portfólio |

```mermaid
flowchart LR
    A[FOCUS Sample Data] --> B[Bronze: billing_focus_raw]
    B --> C[Silver: vw_finops_data_quality]
    C --> D[Gold: vw_looker_finops]
    D --> E[Looker Studio]
    E --> F[Insights e decisões FinOps]
```

A camada Bronze preserva os dados importados; a Silver realiza normalização e controles de qualidade; a Gold disponibiliza campos e regras de negócio para visualização. A utilização de views lógicas evita a duplicação desnecessária de tabelas físicas. O projeto foi planejado para operar dentro da franquia gratuita do GCP, com controles de consumo de consultas e alerta de orçamento. Alertas não constituem limites rígidos de cobrança.

## 4. Estrutura do dashboard

### 4.1. Visão Geral Executiva

Apresenta a situação financeira da amostra, diferenciando o custo faturado de uso do valor líquido após créditos e demais categorias de cobrança.

| Indicador | Resultado |
|---|---:|
| Custo faturado líquido | US$ 833,61 |
| Custo faturado de uso | US$ 2.027,75 |
| Custo de tabela de uso | US$ 2.066,31 |
| Créditos faturados | -US$ 1.196,45 |
| Gasto sem tags | US$ 146,82 |
| Percentual de gasto sem tags | 7,24% |

Visualizações: distribuição do custo faturado de uso por subconta, evolução diária do custo de uso e faturamento líquido e detalhamento financeiro por serviço e categoria.

**Insight:** acompanhar somente o faturamento líquido pode ocultar a exposição financeira associada ao consumo. Caso os créditos terminem e o consumo permaneça constante, o desembolso poderá aumentar.

### 4.2. Governança e Alocação de Custos

Avalia a presença de tags considerando o valor financeiro elegível, e não apenas a quantidade de registros.

| Indicador | Resultado |
|---|---:|
| Gasto elegível | US$ 2.027,75 |
| Gasto com tags | US$ 1.880,93 |
| Gasto sem tags | US$ 146,82 |
| Gasto com classificação indeterminada | US$ 0,00 |
| Cobertura financeira de tags | 92,76% |
| Percentual sem tags | 7,24% |

#### Serviços prioritários para governança

| Serviço | Gasto sem tags |
|---|---:|
| Amazon EC2 | US$ 41,22 |
| Datadog | US$ 40,98 |
| Amazon VPC | US$ 13,11 |
| Amazon RDS | US$ 9,41 |
| Amazon CloudWatch | US$ 9,08 |

EC2 e Datadog concentram aproximadamente 55,99% do gasto sem tags. Os cinco serviços representam aproximadamente 77,51% desse valor.

A página também apresenta a distribuição da cobertura de tags e uma tabela de governança por subconta, permitindo priorizar tanto o impacto financeiro absoluto quanto a proporção de gastos sem tags.

**Insight:** presença de tags não comprova conformidade com uma política corporativa, qualidade dos valores ou identificação efetiva de um responsável. Gastos sem tags não são necessariamente desperdícios.

### 4.3. Insights e Recomendações FinOps

Consolida os principais achados e transforma a análise em ações de negócio.

| Indicador | Resultado |
|---|---:|
| Dependência financeira de créditos | 59,00% |
| Concentração de custos — Atlas Orion | 70,57% |
| Gasto sem tags | US$ 146,82 |
| Concentração de gastos sem tags — EC2 e Datadog | 55,99% |

A subconta Atlas Orion concentra aproximadamente US$ 1.430,99 do custo faturado de uso. A concentração justifica acompanhamento prioritário, mas não comprova ineficiência ou oportunidade de redução de custos.

#### Plano de ação recomendado

| Prioridade | Ação | Responsável sugerido | Prazo sugerido |
|---|---|---|---|
| Alta | Monitorar saldo e previsão de esgotamento dos créditos | FinOps / Financeiro | Imediato |
| Alta | Acompanhar consumo e orçamento da Atlas Orion | FinOps / Gestor de Projeto | Até 30 dias |
| Média | Revisar tagging e alocação, priorizando EC2 e Datadog | Cloud Engineering | Até 60 dias |
| Média | Estabelecer rotina de acompanhamento financeiro | FinOps / Stakeholders | Mensal |

Os responsáveis, prioridades e prazos são propostas ilustrativas. Sua implementação dependeria da estrutura organizacional, dos dados de orçamento, dos saldos de créditos e da validação pelos stakeholders.

## 5. Dicionário de indicadores e regras de negócio

| Indicador | Regra de cálculo | Interpretação |
|---|---|---|
| Custo faturado líquido | SUM(BilledCost) | Total faturado registrado na amostra |
| Custo faturado de uso | SUM(BilledCost), ChargeCategory = Usage | Custo faturado associado ao uso, sem agregar linhas de crédito |
| Custo de tabela de uso | SUM(ListCost), ChargeCategory = Usage | Referência de preço de tabela do uso |
| Créditos faturados | SUM(BilledCost), ChargeCategory = Credit | Impacto financeiro das linhas de crédito |
| Gasto elegível para tags | SUM(BilledCost), Usage e BilledCost > 0 | Denominador da análise de governança |
| Gasto com tags | Soma do gasto elegível classificado com tags | Cobertura financeira absoluta |
| Gasto sem tags | Soma do gasto elegível classificado sem tags | Exposição de alocação baseada em tags |
| Gasto indeterminado | Soma do gasto elegível com classificação indeterminada | Valores cuja presença de tags não pôde ser determinada |
| Cobertura financeira de tags | Gasto com tags / gasto elegível | Proporção financeira com tags |
| Percentual sem tags | Gasto sem tags / gasto elegível | Proporção financeira sem tags |
| Dependência financeira de créditos | ABS(créditos faturados) / custo faturado de uso | Magnitude dos créditos em relação ao custo de uso |
| Concentração Atlas Orion | Custo faturado de uso da subconta / custo faturado de uso total | Participação da subconta no consumo faturado |
| Concentração EC2 e Datadog | Gasto sem tags dos dois serviços / gasto sem tags total | Priorização financeira de governança |

Os indicadores de concentração e dependência são métricas analíticas definidas para este projeto, não métricas normativas do FOCUS. Divisões com denominador zero devem ser tratadas como indisponíveis. Percentuais devem ser calculados pela razão entre somas, não pela média de percentuais individuais.

### Reconciliação financeira

A composição do faturamento líquido da amostra pode ser demonstrada da seguinte forma:

| Categoria de cobrança | BilledCost |
|---|---:|
| Usage | US$ 2.027,75 |
| Credit | -US$ 1.196,45 |
| Purchase | US$ 2,32 |
| Tax | US$ 0,00 |
| **Total** | **US$ 833,61** |

Os totais são calculados antes do arredondamento para exibição. A soma manual dos valores arredondados pode apresentar diferença de um centavo.

## 6. Alinhamento com FinOps

| Capacidade | Aplicação no projeto |
|---|---|
| Data Ingestion | Ingestão de dados padronizados em FOCUS |
| Reporting & Analytics | Visualização e interpretação de indicadores financeiros |
| Allocation | Análise de custos por serviço, subconta e presença de tags |
| Budgeting | Identificação de prioridades para acompanhamento orçamentário |
| Forecasting | Recomendação de monitoramento do esgotamento de créditos |
| Governance, Policy & Risk | Identificação de riscos financeiros e lacunas de tagging |

O dashboard apoia essas capacidades, mas não implementa um processo completo de orçamento, previsão, otimização ou chargeback.

## 7. Qualidade dos dados e limitações

A preparação dos dados incluiu controles de completude, unicidade, reconciliação agregada e consistência de campos financeiros. Foram identificados padrões de arredondamento e divergências envolvendo custos contratados e efetivos que exigiriam validação adicional para uso corporativo.

Por esse motivo, indicadores de economia derivados de EffectiveCost e ContractedCost não foram homologados para a versão executiva. A investigação técnica deve ser documentada separadamente do dashboard.

- A análise utiliza uma amostra educacional, não um ambiente de produção.
- A fatura original não está disponível para conciliação externa.
- A proporção de créditos não informa saldo restante, validade ou data de esgotamento.
- O custo faturado de uso não representa necessariamente custo de tabela ou custo amortizado.
- Não há dados suficientes para quantificar economia potencial, desperdício ou previsão de gastos futuros.
- A presença de tags não comprova conformidade com políticas de governança.
- Os insights textuais e o plano de ação refletem a amostra completa e são estáticos; não devem ser interpretados como recomendações recalculadas por filtros.
- Os valores apresentados são referentes à amostra analisada e podem variar conforme filtros e arredondamento.

## 8. Resultados e valor de negócio

O projeto demonstra como uma camada semântica baseada em FOCUS pode apoiar a comunicação entre FinOps, Financeiro, Engenharia e gestores de projetos, permitindo distinguir consumo de desembolso, identificar riscos associados a créditos e priorizar iniciativas de alocação de custos.

O resultado é um dashboard executivo de três páginas que conecta visibilidade financeira, governança e recomendações práticas, preservando a investigação técnica em documentação complementar.

## 9. Referências

- [FinOps Foundation](https://www.finops.org/)
- [FOCUS — especificação e documentação](https://focus.finops.org/)
- [FOCUS Sample Data — GitHub](https://github.com/FinOps-Open-Cost-and-Usage-Spec/FOCUS-Sample-Data)
- [BigQuery — documentação](https://cloud.google.com/bigquery/docs)
- [Looker Studio — documentação](https://cloud.google.com/looker/docs/studio)

---

**Autora:** Jessica Aparecida Bueno  
**GitHub:** [JessicaApBueno](https://github.com/JessicaApBueno)  
**Finalidade:** Projeto de portfólio em FinOps, Cloud Computing e Data Analytics.
