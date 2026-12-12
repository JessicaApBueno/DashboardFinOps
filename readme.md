# 📊 Dashboard FinOps — Análise de Custos e Otimização (FOCUS v1.0)

Projeto de Engenharia de Dados e FinOps focado na ingestão, padronização e visualização de dados de faturamento em nuvem utilizando o padrão aberto **FOCUS (FinOps Open Cost and Usage Specification)**, desenvolvido pela FinOps Foundation.
<img width="1385" height="1023" alt="image" src="https://github.com/user-attachments/assets/7165bd85-1183-4124-8bef-8410ef9555a3" />

---

## 🎯 Objetivo do Projeto

Demonstrar um fluxo completo de governança e visibilidade financeira em nuvem (*Cloud Financial Management*):
1. **Ingestão de Dados Brutos:** Carga de registros de billing no formato **FOCUS v1.0** (`focus_sample_100000.csv`, recorte AWS com 94.351 registros) para o **Google BigQuery**.
2. **Camada de Modelagem e Tratamento (SQL):** Criação de uma *View* analítica (`vw_looker_finops`) para tipagem segura, tratamento de valores JSON nulos em tags, cálculo de descontos efetivos e preparação de métricas de governança.
3. **Visualização Executiva (BI):** Desenvolvimento de um dashboard interativo no **Looker Studio** para monitoramento de KPIs de economia, alocação de custos por subconta e conformidade de *tagging*.

---

## 🏗️ Arquitetura da Solução

```text
[Dataset FOCUS v1.0 (CSV)] 
        │
        ▼
[Google BigQuery: Tabela Raw (finops_focus.billing_focus_raw)]
        │
        ▼ (SQL View: tipagem, tratamento JSON e métricas FinOps)
[Google BigQuery: View Analítica (finops_focus.vw_looker_finops)]
        │
        ▼
[Looker Studio: Dashboard FinOps Interativo]
```

---

## 📈 Principais Métricas e Resultados Validados (Recorte AWS)

| Indicador (KPI) | Valor Validado | Descrição Técnica (Padrão FOCUS) |
| :--- | :---: | :--- |
| **Custo de Tabela (`ListCost`)** | **$874,26** | Custo bruto baseado nos preços públicos de tabela antes de descontos ou créditos. |
| **Economia e Descontos** | **$569,94** | Diferença entre `ListCost` e `EffectiveCost` (`ListCost - EffectiveCost`), refletindo descontos negociados, compromissos e créditos. |
| **Custo Efetivo (`EffectiveCost`)** | **$304,32** | Custo real amortizado considerando descontos contratuais, reservas e créditos aplicados. |
| **Custo Faturado (`BilledCost`)** | **$833,61** | Valor líquido cobrado na fatura do provedor. |
| **Taxa de Economia Efetiva (ESR)** | **65,19%** | *Effective Savings Rate*: percentual de economia obtido sobre o custo de tabela (`Economia / ListCost`). |
| **Governança — Sem Tags** | **3,91%** | Percentual do custo efetivo de uso bruto (`ChargeCategory != 'Credit'`) pertencente a recursos sem metadados de `Tags`. |

---

## 🛠️ Transformação e Modelagem SQL (`vw_looker_finops`)

Durante a etapa de engenharia no BigQuery, foram aplicados tratamentos essenciais para garantir integridade analítica no Looker Studio:

* **Tipagem Segura (`SAFE_CAST` e `CAST`):** Conversão explícita de métricas financeiras para `FLOAT64` e padronização de identificadores (`BillingAccountId`, `SubAccountId`) para `STRING`.
* **Tratamento de `Tags` em Formato JSON:** Como campos sem etiquetas podem ser armazenados como `NULL` ou como valor JSON nulo (`"NULL"` / `"{}"`), utilizou-se `TO_JSON_STRING(Tags)` combinado com normalização de strings para classificar corretamente recursos com e sem *tags*.
* **Isolamento de Créditos na Governança de Tags:** Registros de crédito (`ChargeCategory = 'Credit'`) não possuem etiquetas de recursos e apresentam valores negativos; portanto, são excluídos do cálculo de conformidade de *tagging* (`custo_efetivo_sem_tag / custo_efetivo_bruto_uso`), seguindo as boas práticas FinOps.

### Código SQL da View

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

---

## 🧮 Campos Calculados no Looker Studio

* **Taxa de Economia Efetiva (ESR):**
  ```text
  CASE WHEN SUM(custo_tabela) = 0 THEN 0 ELSE SUM(economia_descontos) / SUM(custo_tabela) END
  ```
* **Governança — Sem Tags:**
  ```text
  SUM(custo_efetivo_sem_tag) / SUM(custo_efetivo_bruto_uso)
  ```

---

## 💻 Tecnologias Utilizadas

* **Padrão de Dados:** FinOps FOCUS v1.0
* **Data Warehouse:** Google BigQuery (SQL)
* **BI & Data Visualization:** Google Looker Studio
* **Versionamento:** Git & GitHub (ambiente WSL Debian)
