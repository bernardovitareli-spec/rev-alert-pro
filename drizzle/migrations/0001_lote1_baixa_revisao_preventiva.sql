
ALTER TABLE public.historico_revisoes
  ADD COLUMN IF NOT EXISTS ordem_servico_id uuid REFERENCES public.ordens_servico(id) ON DELETE SET NULL;
CREATE UNIQUE INDEX IF NOT EXISTS historico_revisoes_ordem_servico_uidx
  ON public.historico_revisoes (ordem_servico_id) WHERE ordem_servico_id IS NOT NULL;

CREATE OR REPLACE FUNCTION public.baixa_revisao_preventiva()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_rev record;
  v_tipo record;
  v_veic record;
  v_unidade revision_unit;
  v_km integer;
  v_hr integer;
  v_rev_id uuid;
  v_dias integer;
BEGIN
  IF NEW.tipo_manutencao <> 'preventiva' OR NEW.tipo_revisao_id IS NULL
     OR NEW.data_saida IS NULL OR NEW.status <> 'concluida' THEN
    RETURN NEW;
  END IF;

  BEGIN
    SELECT km_atual, hora_atual INTO v_veic FROM public.veiculos WHERE id = NEW.veiculo_id;
    v_km := COALESCE(NEW.km_saida, NEW.km_entrada, v_veic.km_atual);
    v_hr := COALESCE(NEW.horimetro_saida, NEW.horimetro_entrada, v_veic.hora_atual);
    v_dias := GREATEST(NEW.data_saida - NEW.data_entrada, 0);

    SELECT * INTO v_rev FROM public.revisoes
      WHERE veiculo_id = NEW.veiculo_id AND tipo_revisao_id = NEW.tipo_revisao_id
      ORDER BY updated_at DESC LIMIT 1;

    IF FOUND THEN
      v_rev_id := v_rev.id;
      v_unidade := v_rev.unidade;
      IF v_rev.data_revisao IS NULL OR NEW.data_saida >= v_rev.data_revisao THEN
        UPDATE public.revisoes SET
          data_revisao = NEW.data_saida,
          km_revisao = CASE WHEN v_unidade = 'Km' THEN v_km ELSE km_revisao END,
          hora_revisao = CASE WHEN v_unidade = 'Hr' THEN v_hr ELSE hora_revisao END,
          status_execucao = 'realizada'
        WHERE id = v_rev_id;
      END IF;
    ELSE
      SELECT * INTO v_tipo FROM public.tipos_revisao WHERE id = NEW.tipo_revisao_id;
      v_unidade := v_tipo.unidade_padrao;
      IF v_tipo.intervalo_padrao IS NOT NULL AND v_tipo.unidade_padrao IS NOT NULL THEN
        INSERT INTO public.revisoes (veiculo_id, tipo_revisao_id, data_revisao, km_revisao, hora_revisao, intervalo, unidade, status_execucao)
        VALUES (NEW.veiculo_id, NEW.tipo_revisao_id, NEW.data_saida,
          CASE WHEN v_unidade = 'Km' THEN v_km END,
          CASE WHEN v_unidade = 'Hr' THEN v_hr END,
          v_tipo.intervalo_padrao, v_tipo.unidade_padrao, 'realizada')
        RETURNING id INTO v_rev_id;
      END IF;
    END IF;

    INSERT INTO public.historico_revisoes
      (ordem_servico_id, revisao_id, veiculo_id, tipo_revisao_id, data_realizacao, km_realizacao, hora_realizacao, tempo_servico_dias)
    VALUES (NEW.id, v_rev_id, NEW.veiculo_id, NEW.tipo_revisao_id, NEW.data_saida,
      CASE WHEN v_unidade = 'Hr' THEN NULL ELSE v_km END,
      CASE WHEN v_unidade = 'Km' THEN NULL ELSE v_hr END,
      v_dias)
    ON CONFLICT (ordem_servico_id) WHERE ordem_servico_id IS NOT NULL DO UPDATE SET
      revisao_id = EXCLUDED.revisao_id,
      veiculo_id = EXCLUDED.veiculo_id,
      tipo_revisao_id = EXCLUDED.tipo_revisao_id,
      data_realizacao = EXCLUDED.data_realizacao,
      km_realizacao = EXCLUDED.km_realizacao,
      hora_realizacao = EXCLUDED.hora_realizacao,
      tempo_servico_dias = EXCLUDED.tempo_servico_dias;
  EXCEPTION WHEN OTHERS THEN
    RAISE WARNING 'baixa_revisao_preventiva falhou para OS %: %', NEW.id, SQLERRM;
  END;
  RETURN NEW;
END;
$$;
REVOKE EXECUTE ON FUNCTION public.baixa_revisao_preventiva() FROM public, anon, authenticated;

DROP TRIGGER IF EXISTS trg_baixa_revisao_preventiva ON public.ordens_servico;
CREATE TRIGGER trg_baixa_revisao_preventiva
  AFTER INSERT OR UPDATE ON public.ordens_servico
  FOR EACH ROW EXECUTE FUNCTION public.baixa_revisao_preventiva();
