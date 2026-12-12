# 📊 Dashboard FinOps — Análise de Custos e Otimização (FOCUS v1.0)

Este projeto apresenta uma solução analítica de **FinOps** construída de ponta a ponta sobre o padrão aberto **FOCUS (FinOps Open Cost and Usage Specification)** da FinOps Foundation. O objetivo é transformar dados brutos de consumo em nuvem em visibilidade financeira, governança de alocação e inteligência para otimização de custos.

<img width="1377" height="1027" alt="image" src="https://github.com/user-attachments/assets/fb2d46ad-a9aa-4f78-aa4a-ad9ad4ff0035" />

Link: https://datastudio.google.com/reporting/63098004-45f6-4a3c-ad46-83468903567f
---

## 🏗️ Arquitetura e Engenharia de Dados

* **Fonte de Dados:** Dataset oficial de amostra no padrão FOCUS v1.0 (`focus_sample_100000.csv.gz` — 94.351 registros de faturamento em nuvem).
* **Data Warehouse (Google BigQuery):**
  * Ingestão dos dados brutos na tabela `finops_focus.billing_focus_raw`.
  * Criação da camada semântica via *View* otimizada (`finops_focus.vw_looker_finops`) com tipagem segura (`SAFE_CAST`), cálculo de descontos e classificação de governança de tags, reduzindo o volume de dados escaneados pelas consultas do painel.
* **Visualização e BI (Looker Studio):**
  * Conexão direta com a *View* do BigQuery para exploração interativa de KPIs executivos, alocação por subconta, tendência temporal e ranking de serviços.

### Script SQL da Camada Analítica (`vw_looker_finops`)

```sql
CREATE OR REPLACE VIEW `finops_focus.vw_looker_finops` AS
SELECT
  DATE(ChargePeriodStart) AS data_uso,
  ProviderName AS provedor,
  BillingAccountName AS conta_faturamento,
  SubAccountName AS projeto_subconta,
  ServiceCategory AS categoria_servico,
  ServiceName AS servico,
  ChargeCategory AS tipo_cobranca,
  PricingCategory AS modelo_preco,
  RegionName AS regiao,
  SAFE_CAST(EffectiveCost AS FLOAT64) AS custo_efetivo,
  SAFE_CAST(BilledCost AS FLOAT64) AS custo_faturado,
  SAFE_CAST(ListCost AS FLOAT64) AS custo_tabela,
  (SAFE_CAST(ListCost AS FLOAT64) - SAFE_CAST(EffectiveCost AS FLOAT64)) AS economia_descontos,
  CASE 
    WHEN Tags IS NULL OR Tags = '{}' OR Tags = '' THEN 'Sem Tag'
    ELSE 'Com Tag'
  END AS status_tag,
  Tags AS tags_json
FROM `finops_focus.billing_focus_raw`;
```

---

## 🎯 KPIs Respondidos pelo Dashboard

O painel executivo sintetiza 6 indicadores-chave de FinOps:

| KPI | Valor | Pergunta de Negócio que Responde |
| :--- | :---: | :--- |
| **Custo de Tabela (`ListCost`)** | **874,26** | Quanto este ambiente custaria sob demanda (preço público cheio) sem descontos ou compromissos? |
| **Economia com Descontos** | **569,94** | Qual é o valor financeiro absoluto economizado via acordos comerciais, Savings Plans ou reservas? |
| **Custo Efetivo (`EffectiveCost`)** | **304,32** | Qual é o custo real amortizado atribuído ao consumo efetivo dos recursos no período? |
| **Custo Faturado (`BilledCost`)** | **833,61** | Qual é o impacto direto de caixa/fatura emitido pelo provedor no ciclo de cobrança? |
| **Taxa de Economia Efetiva (ESR)** | **65,19%** | Qual é a eficiência financeira total obtida sobre o preço de tabela (`Economia / Custo de Tabela`)? |
| **Governança — Sem Tags** | **0,00%** | Qual percentual do gasto total está sem metadados de identificação (recursos não alocáveis)? |

---

## 📈 Estrutura das Visualizações

### 1. Cartões de Visão Geral (Faixa Superior)
Apresentam a saúde financeira consolidada do ambiente, permitindo contrastar rapidamente o preço bruto de tabela (**874,26**), o custo real amortizado (**304,32**) e o faturamento emitido (**833,61**), além de comprovar 100% de cobertura de tags (**0,00%** sem etiqueta).
<img width="1190" height="240" alt="image" src="https://github.com/user-attachments/assets/3e68e9cb-c453-484f-bc93-fdc65b74cfe4" />

### 2. Alocação por Projeto / Subconta (Gráfico de Barras)
Distribui o `custo_efetivo` por unidade de negócio (`SubAccountName`), viabilizando a cultura de *Accountability* (responsabilização). Identifica os principais centros de consumo — liderados por **Atlas Orion** (**138**) e **Orion Zenith** (**91**), seguidos por **Odyssey Horizon** (**46,32**) e **Nimbus Orion** (**21**) — e isola créditos/ajustes consolidados em **Outros** (**-23**).

<img width="538" height="318" alt="image" src="https://github.com/user-attachments/assets/bd6ae5b2-79d5-4d52-ade5-010d2023aeea" />

### 3. Evolução Diária: Custo Efetivo vs. Custo Faturado (Série Temporal)
Acompanha a tendência diária dos gastos ao longo de setembro, sobrepondo o `custo_efetivo` (custo amortizado pelo uso diário) e o `custo_faturado` (impacto direto na fatura). Facilita a detecção de anomalias, picos de consumo e aplicação de créditos em lote.
<img width="597" height="307" alt="image" src="https://github.com/user-attachments/assets/8716047f-a652-46fe-90ed-9c8ec95d208c" />

### 4. Ranking de Serviços e Eficiência de Descontos (Tabela com Mapa de Calor)
Ordena os **51 serviços** ativos pelo maior `custo_efetivo`, cruzando categoria técnica (`ServiceCategory`), custo efetivo, taxa percentual de economia (`ESR`) e economia absoluta. Direciona ações de *rightsizing* e negociação nos principais ofensores, liderados por **Amazon Elastic Compute Cloud (EC2)** (**217** de custo efetivo, **323,56** de economia e **59,86%** de ESR), **Datadog** (**40,32**) e **Amazon CloudWatch** (**23**).
<img width="1131" height="336" alt="image" src="https://github.com/user-attachments/assets/be48a892-f7cd-4b49-be63-a2e3144b36aa" />

---

## 🔍 Observações Técnicas e Insights Analíticos (FOCUS v1.0)

* **Amortização (`BilledCost` vs. `EffectiveCost`):** Conforme a especificação FOCUS v1.0, o `BilledCost` (**833,61**) reflete encargos integrais no momento da faturação (incluindo compras antecipadas de compromissos), enquanto o `EffectiveCost` (**304,32**) amortiza esses valores pelo uso diário real.
* **Créditos e Ajustes (`ChargeCategory = Credit / Adjustment`):** A barra negativa em **Outros** (**-23**) e a queda abrupta das curvas nos dias **12 e 13 de setembro** (faixa de **-100**) representam créditos promocionais ou estornos aplicados no nível da conta de faturamento sem vínculo com uma subconta específica (`SubAccountName` nulo).
* **Taxa de Economia Nula (`null`) em Serviços sem Uso:** Em serviços provisionados sem consumo no período (como **AWS Glue**, com `ListCost = 0` e `EffectiveCost = 0`), o cálculo de ESR resulta em `0 / 0` (`null`), comportamento esperado no Looker Studio.
* **FinOps Aplicado ao Data Warehouse:** O uso de uma *View* enxuta com tipagem explícita (`SAFE_CAST`) evita *full table scans* desnecessários no BigQuery, mantendo a operação analítica dentro da camada gratuita.

---

## 📚 Referências Técnicas

* [FOCUS Specification v1.0 — Columns & Definitions](https://focus.finops.org/focus-specification/v1-0/)
* [FOCUS Use Cases — FinOps Foundation](https://focus.finops.org/use-cases/)
* [FOCUS Sample Data Repository](https://github.com/FinOps-Open-Cost-and-Usage-Spec/FOCUS-Sample-Data)
