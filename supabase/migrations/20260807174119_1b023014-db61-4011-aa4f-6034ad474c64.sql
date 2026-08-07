CREATE TABLE public.ordens_servico_auditoria (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  ordem_servico_id uuid,
  veiculo_id uuid,
  placa_serie text,
  tag_obra text,
  acao text NOT NULL,
  alteracoes jsonb NOT NULL DEFAULT '[]'::jsonb,
  usuario_id uuid,
  usuario_email text,
  created_at timestamptz NOT NULL DEFAULT now()
);

GRANT SELECT ON public.ordens_servico_auditoria TO authenticated;
GRANT ALL ON public.ordens_servico_auditoria TO service_role;

ALTER TABLE public.ordens_servico_auditoria ENABLE ROW LEVEL SECURITY;

CREATE POLICY "auditoria_select_admin" ON public.ordens_servico_auditoria
FOR SELECT TO authenticated
USING (public.is_admin());

CREATE INDEX idx_os_auditoria_created_at ON public.ordens_servico_auditoria(created_at DESC);
CREATE INDEX idx_os_auditoria_ordem ON public.ordens_servico_auditoria(ordem_servico_id);
CREATE INDEX idx_os_auditoria_usuario ON public.ordens_servico_auditoria(usuario_id);
CREATE INDEX idx_os_auditoria_veiculo ON public.ordens_servico_auditoria(veiculo_id);

CREATE OR REPLACE FUNCTION public.log_ordem_servico_auditoria()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_acao text;
  v_row record;
  v_old jsonb;
  v_new jsonb;
  v_changes jsonb := '[]'::jsonb;
  k text;
  v_uid uuid := auth.uid();
  v_email text;
  v_placa text;
  v_tag text;
  ignored text[] := ARRAY['updated_at','created_at','id'];
BEGIN
  IF TG_OP = 'INSERT' THEN
    v_acao := 'criada'; v_row := NEW;
  ELSIF TG_OP = 'UPDATE' THEN
    v_acao := 'editada'; v_row := NEW;
  ELSE
    v_acao := 'excluida'; v_row := OLD;
  END IF;

  SELECT email INTO v_email FROM public.profiles WHERE user_id = v_uid LIMIT 1;
  SELECT placa_serie, tag_obra INTO v_placa, v_tag FROM public.veiculos WHERE id = v_row.veiculo_id;

  IF TG_OP = 'UPDATE' THEN
    v_old := to_jsonb(OLD);
    v_new := to_jsonb(NEW);
    FOR k IN SELECT jsonb_object_keys(v_new) LOOP
      IF NOT (k = ANY(ignored)) AND (v_old -> k) IS DISTINCT FROM (v_new -> k) THEN
        v_changes := v_changes || jsonb_build_object('campo', k, 'de', v_old -> k, 'para', v_new -> k);
      END IF;
    END LOOP;
    IF jsonb_array_length(v_changes) = 0 THEN
      RETURN NEW;
    END IF;
  ELSIF TG_OP = 'DELETE' THEN
    v_changes := to_jsonb(OLD);
  ELSE
    v_changes := to_jsonb(NEW);
  END IF;

  INSERT INTO public.ordens_servico_auditoria
    (ordem_servico_id, veiculo_id, placa_serie, tag_obra, acao, alteracoes, usuario_id, usuario_email)
  VALUES
    (v_row.id, v_row.veiculo_id, v_placa, v_tag, v_acao, v_changes, v_uid, v_email);

  RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.log_ordem_servico_auditoria() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER trg_ordens_servico_auditoria
AFTER INSERT OR UPDATE OR DELETE ON public.ordens_servico
FOR EACH ROW EXECUTE FUNCTION public.log_ordem_servico_auditoria();