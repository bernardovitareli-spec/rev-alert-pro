DROP POLICY IF EXISTS oficinas_select ON public.oficinas;
CREATE POLICY oficinas_select ON public.oficinas FOR SELECT TO authenticated
  USING ((select public.is_admin()) OR (select public.is_mc_staff()));