
CREATE OR REPLACE FUNCTION public.is_mc_staff()
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles p JOIN public.empresas e ON e.id = p.empresa_id
    WHERE p.user_id = auth.uid() AND e.nome = 'MC Terraplenagem'
  )
$$;
REVOKE EXECUTE ON FUNCTION public.is_mc_staff() FROM public, anon;
GRANT EXECUTE ON FUNCTION public.is_mc_staff() TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.can_read_empresa(_empresa_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT public.is_admin() OR public.is_mc_staff() OR _empresa_id = public.user_empresa_id()
$$;
CREATE OR REPLACE FUNCTION public.can_write_operacional(_empresa_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT public.is_admin() OR (NOT public.is_apontador() AND (public.is_mc_staff() OR _empresa_id = public.user_empresa_id()))
$$;
REVOKE EXECUTE ON FUNCTION public.can_read_empresa(uuid) FROM public, anon;
REVOKE EXECUTE ON FUNCTION public.can_write_operacional(uuid) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.can_read_empresa(uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.can_write_operacional(uuid) TO authenticated, service_role;

-- VEICULOS
DROP POLICY IF EXISTS veiculos_select ON public.veiculos;
DROP POLICY IF EXISTS veiculos_insert ON public.veiculos;
DROP POLICY IF EXISTS veiculos_update ON public.veiculos;
DROP POLICY IF EXISTS veiculos_delete ON public.veiculos;
CREATE POLICY veiculos_select ON public.veiculos FOR SELECT TO authenticated USING (public.can_read_empresa(empresa_id));
CREATE POLICY veiculos_insert ON public.veiculos FOR INSERT TO authenticated WITH CHECK ((select public.is_admin()));
CREATE POLICY veiculos_update ON public.veiculos FOR UPDATE TO authenticated USING ((select public.is_admin())) WITH CHECK ((select public.is_admin()));
CREATE POLICY veiculos_delete ON public.veiculos FOR DELETE TO authenticated USING ((select public.is_admin()));

-- EMPRESAS
DROP POLICY IF EXISTS empresas_select ON public.empresas;
DROP POLICY IF EXISTS empresas_update ON public.empresas;
CREATE POLICY empresas_select ON public.empresas FOR SELECT TO authenticated USING (public.can_read_empresa(id));
CREATE POLICY empresas_update ON public.empresas FOR UPDATE TO authenticated USING ((select public.is_admin())) WITH CHECK ((select public.is_admin()));

-- CONTRATOS
DROP POLICY IF EXISTS contratos_select ON public.contratos;
DROP POLICY IF EXISTS contratos_insert ON public.contratos;
DROP POLICY IF EXISTS contratos_update ON public.contratos;
DROP POLICY IF EXISTS contratos_delete ON public.contratos;
CREATE POLICY contratos_select ON public.contratos FOR SELECT TO authenticated USING (public.can_read_empresa(empresa_id));
CREATE POLICY contratos_insert ON public.contratos FOR INSERT TO authenticated WITH CHECK ((select public.is_admin()));
CREATE POLICY contratos_update ON public.contratos FOR UPDATE TO authenticated USING ((select public.is_admin())) WITH CHECK ((select public.is_admin()));
CREATE POLICY contratos_delete ON public.contratos FOR DELETE TO authenticated USING ((select public.is_admin()));

-- ORDENS_SERVICO
DROP POLICY IF EXISTS os_select ON public.ordens_servico;
DROP POLICY IF EXISTS os_insert ON public.ordens_servico;
DROP POLICY IF EXISTS os_update ON public.ordens_servico;
DROP POLICY IF EXISTS os_delete ON public.ordens_servico;
CREATE POLICY os_select ON public.ordens_servico FOR SELECT TO authenticated USING (public.can_read_empresa(public.veiculo_empresa_id(veiculo_id)));
CREATE POLICY os_insert ON public.ordens_servico FOR INSERT TO authenticated WITH CHECK (public.can_write_operacional(public.veiculo_empresa_id(veiculo_id)));
CREATE POLICY os_update ON public.ordens_servico FOR UPDATE TO authenticated USING (public.can_write_operacional(public.veiculo_empresa_id(veiculo_id))) WITH CHECK (public.can_write_operacional(public.veiculo_empresa_id(veiculo_id)));
CREATE POLICY os_delete ON public.ordens_servico FOR DELETE TO authenticated USING ((select public.is_admin()));

-- REVISOES
DROP POLICY IF EXISTS revisoes_select ON public.revisoes;
DROP POLICY IF EXISTS revisoes_insert ON public.revisoes;
DROP POLICY IF EXISTS revisoes_update ON public.revisoes;
DROP POLICY IF EXISTS revisoes_delete ON public.revisoes;
CREATE POLICY revisoes_select ON public.revisoes FOR SELECT TO authenticated USING (public.can_read_empresa(public.veiculo_empresa_id(veiculo_id)));
CREATE POLICY revisoes_insert ON public.revisoes FOR INSERT TO authenticated WITH CHECK (public.can_write_operacional(public.veiculo_empresa_id(veiculo_id)));
CREATE POLICY revisoes_update ON public.revisoes FOR UPDATE TO authenticated USING (public.can_write_operacional(public.veiculo_empresa_id(veiculo_id))) WITH CHECK (public.can_write_operacional(public.veiculo_empresa_id(veiculo_id)));
CREATE POLICY revisoes_delete ON public.revisoes FOR DELETE TO authenticated USING ((select public.is_admin()));

-- HISTORICO
DROP POLICY IF EXISTS historico_select ON public.historico_revisoes;
DROP POLICY IF EXISTS historico_insert ON public.historico_revisoes;
DROP POLICY IF EXISTS historico_update ON public.historico_revisoes;
DROP POLICY IF EXISTS historico_delete ON public.historico_revisoes;
CREATE POLICY historico_select ON public.historico_revisoes FOR SELECT TO authenticated USING (public.can_read_empresa(public.veiculo_empresa_id(veiculo_id)));
CREATE POLICY historico_insert ON public.historico_revisoes FOR INSERT TO authenticated WITH CHECK (public.can_write_operacional(public.veiculo_empresa_id(veiculo_id)));
CREATE POLICY historico_update ON public.historico_revisoes FOR UPDATE TO authenticated USING (public.can_write_operacional(public.veiculo_empresa_id(veiculo_id))) WITH CHECK (public.can_write_operacional(public.veiculo_empresa_id(veiculo_id)));
CREATE POLICY historico_delete ON public.historico_revisoes FOR DELETE TO authenticated USING ((select public.is_admin()));

-- AVARIAS_FOTOS
DROP POLICY IF EXISTS avarias_select ON public.avarias_fotos;
DROP POLICY IF EXISTS avarias_insert ON public.avarias_fotos;
DROP POLICY IF EXISTS avarias_update ON public.avarias_fotos;
DROP POLICY IF EXISTS avarias_delete ON public.avarias_fotos;
CREATE POLICY avarias_select ON public.avarias_fotos FOR SELECT TO authenticated USING (public.can_read_empresa(public.ordem_servico_empresa_id(ordem_servico_id)));
CREATE POLICY avarias_insert ON public.avarias_fotos FOR INSERT TO authenticated WITH CHECK (public.can_write_operacional(public.ordem_servico_empresa_id(ordem_servico_id)));
CREATE POLICY avarias_update ON public.avarias_fotos FOR UPDATE TO authenticated USING (public.can_write_operacional(public.ordem_servico_empresa_id(ordem_servico_id))) WITH CHECK (public.can_write_operacional(public.ordem_servico_empresa_id(ordem_servico_id)));
CREATE POLICY avarias_delete ON public.avarias_fotos FOR DELETE TO authenticated USING ((select public.is_admin()));

-- STORAGE
DROP POLICY IF EXISTS documentos_veiculos_select_empresa ON storage.objects;
DROP POLICY IF EXISTS documentos_veiculos_insert_empresa ON storage.objects;
DROP POLICY IF EXISTS documentos_veiculos_update_empresa ON storage.objects;
DROP POLICY IF EXISTS documentos_veiculos_delete_empresa ON storage.objects;
DROP POLICY IF EXISTS notas_fiscais_select_empresa ON storage.objects;
DROP POLICY IF EXISTS notas_fiscais_insert_empresa ON storage.objects;
DROP POLICY IF EXISTS notas_fiscais_update_empresa ON storage.objects;
DROP POLICY IF EXISTS notas_fiscais_delete_empresa ON storage.objects;
DROP POLICY IF EXISTS avarias_fotos_select_empresa ON storage.objects;
DROP POLICY IF EXISTS avarias_fotos_insert_empresa ON storage.objects;
DROP POLICY IF EXISTS avarias_fotos_update_empresa ON storage.objects;
DROP POLICY IF EXISTS avarias_fotos_delete_empresa ON storage.objects;

CREATE POLICY documentos_veiculos_select_empresa ON storage.objects FOR SELECT TO authenticated
  USING (bucket_id = 'documentos-veiculos' AND public.can_read_empresa(public.veiculo_empresa_id(((storage.foldername(name))[1])::uuid)));
CREATE POLICY documentos_veiculos_insert_empresa ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'documentos-veiculos' AND public.is_admin());
CREATE POLICY documentos_veiculos_update_empresa ON storage.objects FOR UPDATE TO authenticated
  USING (bucket_id = 'documentos-veiculos' AND public.is_admin()) WITH CHECK (bucket_id = 'documentos-veiculos' AND public.is_admin());
CREATE POLICY documentos_veiculos_delete_empresa ON storage.objects FOR DELETE TO authenticated
  USING (bucket_id = 'documentos-veiculos' AND public.is_admin());

CREATE POLICY notas_fiscais_select_empresa ON storage.objects FOR SELECT TO authenticated
  USING (bucket_id = 'notas-fiscais' AND public.can_read_empresa(public.revisao_empresa_id(((storage.foldername(name))[1])::uuid)));
CREATE POLICY notas_fiscais_insert_empresa ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'notas-fiscais' AND public.can_write_operacional(public.revisao_empresa_id(((storage.foldername(name))[1])::uuid)));
CREATE POLICY notas_fiscais_update_empresa ON storage.objects FOR UPDATE TO authenticated
  USING (bucket_id = 'notas-fiscais' AND public.can_write_operacional(public.revisao_empresa_id(((storage.foldername(name))[1])::uuid)))
  WITH CHECK (bucket_id = 'notas-fiscais' AND public.can_write_operacional(public.revisao_empresa_id(((storage.foldername(name))[1])::uuid)));
CREATE POLICY notas_fiscais_delete_empresa ON storage.objects FOR DELETE TO authenticated
  USING (bucket_id = 'notas-fiscais' AND public.is_admin());

CREATE POLICY avarias_fotos_select_empresa ON storage.objects FOR SELECT TO authenticated
  USING (bucket_id = 'avarias-fotos' AND public.can_read_empresa(public.ordem_servico_empresa_id(((storage.foldername(name))[1])::uuid)));
CREATE POLICY avarias_fotos_insert_empresa ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'avarias-fotos' AND public.can_write_operacional(public.ordem_servico_empresa_id(((storage.foldername(name))[1])::uuid)));
CREATE POLICY avarias_fotos_update_empresa ON storage.objects FOR UPDATE TO authenticated
  USING (bucket_id = 'avarias-fotos' AND public.can_write_operacional(public.ordem_servico_empresa_id(((storage.foldername(name))[1])::uuid)))
  WITH CHECK (bucket_id = 'avarias-fotos' AND public.can_write_operacional(public.ordem_servico_empresa_id(((storage.foldername(name))[1])::uuid)));
CREATE POLICY avarias_fotos_delete_empresa ON storage.objects FOR DELETE TO authenticated
  USING (bucket_id = 'avarias-fotos' AND public.is_admin());

-- PROFILES: travar empresa
DROP POLICY IF EXISTS "Users can update their own profile" ON public.profiles;
CREATE POLICY "Users can update their own profile" ON public.profiles FOR UPDATE TO authenticated
  USING ((select auth.uid()) = user_id OR (select public.is_admin()))
  WITH CHECK ((select auth.uid()) = user_id OR (select public.is_admin()));

CREATE OR REPLACE FUNCTION public.profiles_protect_empresa()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF auth.uid() IS NOT NULL AND NOT public.is_admin() THEN
    IF NEW.empresa_id IS DISTINCT FROM OLD.empresa_id OR NEW.user_id IS DISTINCT FROM OLD.user_id THEN
      RAISE EXCEPTION 'Somente administradores podem alterar a empresa do perfil';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;
DROP TRIGGER IF EXISTS profiles_protect_empresa ON public.profiles;
CREATE TRIGGER profiles_protect_empresa BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.profiles_protect_empresa();

-- KPIs: wrapper com validação
ALTER FUNCTION public.get_fleet_kpis(uuid) RENAME TO get_fleet_kpis_internal;
REVOKE EXECUTE ON FUNCTION public.get_fleet_kpis_internal(uuid) FROM public, anon, authenticated;

CREATE OR REPLACE FUNCTION public.get_fleet_kpis(p_empresa_id uuid DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Não autenticado';
  END IF;
  IF public.is_admin() OR public.is_mc_staff() THEN
    RETURN public.get_fleet_kpis_internal(p_empresa_id);
  END IF;
  RETURN public.get_fleet_kpis_internal(public.user_empresa_id());
END;
$$;
REVOKE EXECUTE ON FUNCTION public.get_fleet_kpis(uuid) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.get_fleet_kpis(uuid) TO authenticated, service_role;
