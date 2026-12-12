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
