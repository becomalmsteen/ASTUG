-- Permitir que utilizadores com role=manager criem notificações para qualquer aluno.

CREATE POLICY "notif_insert_manager"
  ON public.app_notifications FOR INSERT TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.profiles p
      WHERE p.id = auth.uid() AND p.role = 'manager'
    )
  );

CREATE POLICY "notif_select_manager"
  ON public.app_notifications FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.profiles p
      WHERE p.id = auth.uid() AND p.role = 'manager'
    )
  );
