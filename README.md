# 📊 Dashboard FinOps — Análise de Custos e Otimização (FOCUS v1.0)

Este projeto apresenta uma solução analítica de **FinOps** construída de ponta a ponta sobre o padrão aberto **FOCUS (FinOps Open Cost and Usage Specification)** da FinOps Foundation. O objetivo é transformar dados brutos de consumo em nuvem em visibilidade financeira, governança de alocação e inteligência para otimização de custos.

<img width="1390" height="1032" alt="image" src="https://github.com/user-attachments/assets/2a16859f-98cb-4cae-ac5a-dc6ff8f7812e" />



---

## 🏗️ Arquitetura da Solução e Engenharia de Dados

```text
+-----------------------------------+
|  FOCUS v1.0 Sample Dataset (CSV)  |
|  focus_sample_100000.csv.gz       |
|  (94.351 registros AWS analisados)|
+-----------------+-----------------+
                  |
                  v  Ingestão Bruta
+-----------------------------------+
|  Google BigQuery (Raw Layer)      |
|  finops_focus.billing_focus_raw   |
+-----------------+-----------------+
                  |
                  v  Camada Semântica & Tratamento JSON/Tipos
+-----------------------------------+
|  Google BigQuery (Analytics View) |
|  finops_focus.vw_looker_finops    |
|  - Tipagem segura (SAFE_CAST)     |
|  - Normalização JSON (Tags)       |
|  - Métricas base de uso e tags    |
+-----------------+-----------------+
                  |
                  v  Conector Nativo BigQuery
+-----------------------------------+
|  Looker Studio (Camada de BI)     |
|  - Campos calculados agregados    |
|  - Scorecards executivos (KPIs)   |
|  - Alocação, Série Temporal & Top |
+-----------------------------------+
```

- **Fonte de Dados:** Dataset oficial de amostra no padrão FOCUS v1.0 (`focus_sample_100000.csv.gz` — 94.351 registros de faturamento na AWS).
- **Data Warehouse (Google BigQuery):**
  - Ingestão dos dados brutos na tabela `finops_focus.billing_focus_raw`.
  - Criação da camada semântica via *View* otimizada (`finops_focus.vw_looker_finops`) com tipagem segura (`SAFE_CAST`), normalização de campos JSON (`TO_JSON_STRING(Tags)` para capturar valores nulos/vazios sem `SAFE.TO_JSON_STRING`), cálculo de descontos e classificação de governança de tags, reduzindo o volume de dados escaneados pelas consultas do painel.
- **Visualização e BI (Looker Studio):**
  - Conexão direta com a *View* do BigQuery (`vw_looker_finops`) para exploração interativa de KPIs executivos, alocação por subconta, tendência temporal e ranking de serviços, combinando métricas agregadas da *View* e campos calculados no Looker Studio.

### Script SQL da Camada Analítica (`vw_looker_finops`)

```sql
CREATE OR REPLACE VIEW `finops_focus.vw_looker_finops` AS
WITH base AS (
  SELECT
    DATE(ChargePeriodStart) AS data_uso,
    TRIM(CAST(ProviderName AS STRING)) AS provedor,
    COALESCE(
      NULLIF(TRIM(CAST(BillingAccountName AS STRING)), ''),
      CAST(BillingAccountId AS STRING)
    ) AS conta_faturamento,
    COALESCE(
      NULLIF(TRIM(CAST(SubAccountName AS STRING)), ''),
      CAST(SubAccountId AS STRING),
      'Sem Subconta'
    ) AS subconta_nome,
    CAST(SubAccountId AS STRING) AS subconta_id,
    CASE
      WHEN ServiceCategory IS NULL OR TRIM(CAST(ServiceCategory AS STRING)) = '' THEN 'Não Categorizado'
      WHEN LOWER(TRIM(CAST(ServiceCategory AS STRING))) = 'others' THEN 'Other'
      ELSE TRIM(CAST(ServiceCategory AS STRING))
    END AS categoria_servico,
    TRIM(CAST(ServiceName AS STRING)) AS servico,
    INITCAP(TRIM(CAST(ChargeCategory AS STRING))) AS tipo_cobranca,
    COALESCE(INITCAP(TRIM(CAST(PricingCategory AS STRING))), 'Não Informado') AS modelo_preco,
    COALESCE(NULLIF(TRIM(CAST(RegionName AS STRING)), ''), 'Global / Não Aplicável') AS regiao,
    COALESCE(SAFE_CAST(EffectiveCost AS FLOAT64), 0.0) AS custo_efetivo,
    COALESCE(SAFE_CAST(BilledCost AS FLOAT64), 0.0) AS custo_faturado,
    COALESCE(
      SAFE_CAST(ListCost AS FLOAT64),
      SAFE_CAST(BilledCost AS FLOAT64),
      0.0
    ) AS custo_tabela,
    TO_JSON_STRING(Tags) AS tag_json_raw,
    Tags AS tags_json
  FROM `finops_focus.billing_focus_raw`
),
tagged AS (
  SELECT
    *,
    CASE
      WHEN tag_json_raw IS NULL THEN TRUE
      WHEN LOWER(TRIM(REPLACE(tag_json_raw, '"', ''))) IN ('', 'null', 'none', '{}', '[]') THEN TRUE
      ELSE FALSE
    END AS is_sem_tag
  FROM base
)
SELECT
  data_uso,
  provedor,
  conta_faturamento,
  subconta_nome AS projeto_subconta,
  CONCAT(subconta_nome, ' (', provedor, ')') AS projeto_subconta_provedor,
  categoria_servico,
  servico,
  tipo_cobranca,
  modelo_preco,
  regiao,
  custo_efetivo,
  custo_faturado,
  custo_tabela,
  (custo_tabela - custo_efetivo) AS economia_descontos,
  CASE WHEN is_sem_tag THEN 'Sem Tag' ELSE 'Com Tag' END AS status_tag,
  CASE
    WHEN is_sem_tag AND LOWER(tipo_cobranca) != 'credit' THEN custo_efetivo
    ELSE 0.0
  END AS custo_efetivo_sem_tag,
  CASE
    WHEN LOWER(tipo_cobranca) != 'credit' THEN custo_efetivo
    ELSE 0.0
  END AS custo_efetivo_bruto_uso,
  CASE WHEN is_sem_tag THEN 1 ELSE 0 END AS qtd_linhas_sem_tag,
  tags_json
FROM tagged;
```

### Campos Calculados no Looker Studio

| Campo / Métrica | Fórmula no Looker Studio | Tipo / Formatação | Finalidade |
| :--- | :--- | :---: | :--- |
| **Taxa de Economia Efetiva (`ESR`)** | `SUM(economia_descontos) / SUM(custo_tabela)` | Percentagem (`0,00%`) | Mede a eficiência financeira total obtida sobre o preço de tabela. |
| **Governança-Sem Tags** | `SUM(custo_efetivo_sem_tag) / SUM(custo_efetivo_bruto_uso)` | Percentagem (`0,00%`) | Calcula a proporção do gasto bruto de uso (`$58,32` sobre `$1.493,32` na AWS = `3,91%`) sem metadados de tags. |

---

## 🎯 KPIs Respondidos pelo Dashboard

O painel executivo sintetiza 6 indicadores-chave de FinOps:

| KPI | Valor | Pergunta de Negócio que Responde |
| :--- | :---: | :--- |
| **Custo de Tabela (`custo_tabela`)** | **$874,26** | Quanto este ambiente custaria sob demanda (preço público cheio) sem descontos ou compromissos? |
| **Economia com Descontos (`economia_descontos`)** | **$569,94** | Qual é o valor financeiro absoluto economizado via acordos comerciais, Savings Plans ou reservas? |
| **Custo Efetivo (`custo_efetivo`)** | **$304,32** | Qual é o custo real amortizado atribuído ao consumo efetivo dos recursos no período? |
| **Custo Faturado (`custo_faturado`)** | **$833,61** | Qual é o impacto direto de caixa/fatura emitido pelo provedor no ciclo de cobrança? |
| **Taxa de Economia Efetiva** | **65,19%** | Qual é a eficiência financeira total obtida sobre o preço de tabela (`Economia / Custo de Tabela`)? |
| **Governança-Sem Tags** | **3,91%** | Qual percentual do gasto bruto de uso está sem metadados de identificação (recursos não alocáveis)? |

---

## 📈 Estrutura das Visualizações

### 1. Cartões de Visão Geral (Faixa Superior)
Apresentam a saúde financeira consolidada do ambiente, permitindo contrastar rapidamente o preço bruto de tabela (**$874,26**), a economia com descontos (**$569,94**), o custo real amortizado (**$304,32**) e o faturamento emitido (**$833,61**), além de monitorar a taxa de economia (**65,19%**) e o percentual sem tags (**3,91%**).
<img width="1195" height="240" alt="image" src="https://github.com/user-attachments/assets/34667f08-e1ae-4835-af75-e533c7083152" />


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

- **Amortização (`BilledCost` vs. `EffectiveCost`):** Conforme a especificação FOCUS v1.0, o `BilledCost` (**$833,61**) reflete encargos integrais no momento da faturação (incluindo compras antecipadas de compromissos), enquanto o `EffectiveCost` (**$304,32**) amortiza esses valores pelo uso diário real.
- **Tratamento de `Tags` JSON Nulos no BigQuery:** Quando a coluna `Tags` é tipada como `JSON`, valores vazios/nulos podem aparecer como JSON `null` (`TO_JSON_STRING(Tags)` retornando `'null'`), exigindo verificação explícita em string normalizada (sem usar `SAFE.TO_JSON_STRING`, não suportado no BigQuery) e agregação `SUM(...) / SUM(...)` no Looker Studio para refletir corretamente os **3,91%** de gasto bruto de uso sem tags na AWS.
- **Créditos e Ajustes (`ChargeCategory = Credit / Adjustment`):** A barra negativa em **Outros** (**-23**) e a queda abrupta das curvas nos dias **12 e 13 de setembro** (faixa de **-100**) representam créditos promocionais ou estornos aplicados no nível da conta de faturamento sem vínculo com uma subconta específica (`SubAccountName` nulo).
- **Taxa de Economia Nula (`null`) em Serviços sem Uso:** Em serviços provisionados sem consumo no período (como **AWS Glue**, com `ListCost = 0` e `EffectiveCost = 0`), o cálculo de ESR resulta em `0 / 0` (`null`), comportamento esperado no Looker Studio.
- **FinOps Aplicado ao Data Warehouse:** O uso de uma *View* enxuta com tipagem explícita (`SAFE_CAST`) evita *full table scans* desnecessários no BigQuery, mantendo a operação analítica dentro da camada gratuita.

---

## 📚 Referências Técnicas

- [FOCUS Specification v1.0 — Columns & Definitions](https://focus.finops.org/focus-specification/v1-0/)
- [FOCUS Use Cases — FinOps Foundation](https://focus.finops.org/use-cases/)
- [FOCUS Sample Data Repository](https://github.com/FinOps-Open-Cost-and-Usage-Spec/FOCUS-Sample-Data)
