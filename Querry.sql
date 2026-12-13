WITH base AS (
  SELECT
    *,

    -- Normalizacao de compromissos
    NULLIF(
      NULLIF(
        TRIM(CAST(CommitmentDiscountId AS STRING)),
        ''
      ),
      CASE
        WHEN LOWER(TRIM(CAST(
          CommitmentDiscountId AS STRING
        ))) = 'null'
        THEN TRIM(CAST(CommitmentDiscountId AS STRING))
      END
    ) AS compromisso_id_normalizado,

    -- Normalizacao da classe de cobranca
    NULLIF(
      NULLIF(
        LOWER(TRIM(CAST(ChargeClass AS STRING))),
        'null'
      ),
      ''
    ) AS classe_cobranca_normalizada,

    -- Conversoes financeiras
    SAFE_CAST(ListCost AS BIGNUMERIC)
      AS dq_custo_tabela,

    SAFE_CAST(ContractedCost AS BIGNUMERIC)
      AS dq_custo_contratado,

    SAFE_CAST(BilledCost AS BIGNUMERIC)
      AS dq_custo_faturado,

    SAFE_CAST(EffectiveCost AS BIGNUMERIC)
      AS dq_custo_efetivo,

    SAFE_CAST(ListUnitPrice AS BIGNUMERIC)
      AS dq_preco_tabela,

    SAFE_CAST(ContractedUnitPrice AS BIGNUMERIC)
      AS dq_preco_contratado,

    SAFE_CAST(PricingQuantity AS BIGNUMERIC)
      AS dq_quantidade_precificacao

  FROM `finops_focus.billing_focus_raw`
),

calculos AS (
  SELECT
    *,

    SAFE_MULTIPLY(
      dq_preco_tabela,
      dq_quantidade_precificacao
    ) AS dq_custo_tabela_calculado,

    SAFE_MULTIPLY(
      dq_preco_contratado,
      dq_quantidade_precificacao
    ) AS dq_custo_contratado_calculado

  FROM base
),

controles AS (
  SELECT
    *,

    -- CT-01: completude financeira
    CASE
      WHEN dq_custo_tabela IS NULL
        OR dq_custo_contratado IS NULL
        OR dq_custo_faturado IS NULL
        OR dq_custo_efetivo IS NULL
      THEN 'Campo nulo ou invalido'
      ELSE 'Conforme no teste'
    END AS dq_ct01_status,

    -- CT-06: identificacao de compromissos
    CASE
      WHEN compromisso_id_normalizado IS NULL
        THEN 'Sem compromisso identificado'
      ELSE 'Com compromisso identificado'
    END AS dq_status_compromisso,

    -- CT-04: consistencia do ListCost
    CASE
      WHEN ChargeCategory IS NULL
        OR ChargeCategory NOT IN ('Usage', 'Purchase')
        THEN 'Nao avaliado'

      WHEN classe_cobranca_normalizada = 'correction'
        THEN 'Excecao normativa'

      WHEN dq_preco_tabela IS NULL
        OR dq_quantidade_precificacao IS NULL
        OR dq_custo_tabela IS NULL
        THEN 'Campo nulo ou invalido'

      WHEN dq_custo_tabela_calculado IS NULL
        THEN 'Falha no calculo'

      WHEN ABS(
        dq_custo_tabela
        - dq_custo_tabela_calculado
      ) <= 0.000001
        THEN 'Conforme no teste'

      ELSE 'Divergente no teste'
    END AS dq_ct04_status,

    -- CT-05: consistencia do ContractedCost
    CASE
      WHEN ChargeCategory IS NULL
        OR ChargeCategory NOT IN ('Usage', 'Purchase')
        THEN 'Nao avaliado'

      WHEN classe_cobranca_normalizada = 'correction'
        THEN 'Excecao normativa'

      WHEN dq_preco_contratado IS NULL
        OR dq_quantidade_precificacao IS NULL
        OR dq_custo_contratado IS NULL
        THEN 'Campo nulo ou invalido'

      WHEN dq_custo_contratado_calculado IS NULL
        THEN 'Falha no calculo'

      WHEN ABS(
        dq_custo_contratado
        - dq_custo_contratado_calculado
      ) <= 0.000001
        THEN 'Conforme no teste'

      ELSE 'Divergente no teste'
    END AS dq_ct05_status

  FROM calculos
)

SELECT
  *,

  -- Diferencas matematicas brutas
  dq_custo_tabela
    - dq_custo_tabela_calculado
    AS dq_ct04_diferenca_liquida,

  ABS(
    dq_custo_tabela
    - dq_custo_tabela_calculado
  ) AS dq_ct04_diferenca_absoluta,

  dq_custo_contratado
    - dq_custo_contratado_calculado
    AS dq_ct05_diferenca_liquida,

  ABS(
    dq_custo_contratado
    - dq_custo_contratado_calculado
  ) AS dq_ct05_diferenca_absoluta,

  -- Divergencias elegiveis para os KPIs
  CASE
    WHEN dq_ct04_status = 'Divergente no teste'
    THEN ABS(
      dq_custo_tabela
      - dq_custo_tabela_calculado
    )
    ELSE 0
  END AS dq_ct04_divergencia_auditada,

  CASE
    WHEN dq_ct05_status = 'Divergente no teste'
    THEN ABS(
      dq_custo_contratado
      - dq_custo_contratado_calculado
    )
    ELSE 0
  END AS dq_ct05_divergencia_auditada

FROM controles
