-- ============================================================================
-- 010_scanned_documents.sql
-- AI Document Scanner & Smart PDF Manager: storage bucket, table & RLS
-- ============================================================================

-- 1. Dedicated private storage bucket for scanned documents & PDFs
INSERT INTO storage.buckets (id, name, public)
VALUES ('scanned-documents', 'scanned-documents', false)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS "Users can upload own scanned documents" ON storage.objects;
CREATE POLICY "Users can upload own scanned documents"
  ON storage.objects FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'scanned-documents'
    AND (storage.foldername(name))[1] = 'users'
    AND (storage.foldername(name))[2] = auth.uid()::text
  );

DROP POLICY IF EXISTS "Users can view own scanned documents" ON storage.objects;
CREATE POLICY "Users can view own scanned documents"
  ON storage.objects FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'scanned-documents'
    AND (
      ((storage.foldername(name))[1] = 'users' AND (storage.foldername(name))[2] = auth.uid()::text)
      OR public.is_admin()
    )
  );

DROP POLICY IF EXISTS "Users can delete own scanned documents" ON storage.objects;
CREATE POLICY "Users can delete own scanned documents"
  ON storage.objects FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'scanned-documents'
    AND (storage.foldername(name))[1] = 'users'
    AND (storage.foldername(name))[2] = auth.uid()::text
  );

-- 2. Scanned Documents metadata table
CREATE TABLE IF NOT EXISTS public.scanned_documents (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  document_name TEXT NOT NULL,
  document_type TEXT NOT NULL DEFAULT 'general',
  category TEXT NOT NULL DEFAULT 'Other Documents',
  folder_name TEXT DEFAULT '',
  original_file_paths JSONB NOT NULL DEFAULT '[]'::jsonb,
  pdf_storage_path TEXT DEFAULT '',
  extracted_text TEXT NOT NULL DEFAULT '',
  ai_extracted_data JSONB NOT NULL DEFAULT '{}'::jsonb,
  summary TEXT NOT NULL DEFAULT '',
  page_count INT NOT NULL DEFAULT 1,
  file_size BIGINT NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_scanned_documents_user_created
  ON public.scanned_documents (user_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_scanned_documents_category
  ON public.scanned_documents (user_id, category);

DROP TRIGGER IF EXISTS update_scanned_documents_updated_at ON public.scanned_documents;
CREATE TRIGGER update_scanned_documents_updated_at
  BEFORE UPDATE ON public.scanned_documents
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();

ALTER TABLE public.scanned_documents ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "scanned_documents_select_own_or_admin" ON public.scanned_documents;
CREATE POLICY "scanned_documents_select_own_or_admin"
  ON public.scanned_documents FOR SELECT
  USING (auth.uid() = user_id OR public.is_admin());

DROP POLICY IF EXISTS "scanned_documents_insert_own" ON public.scanned_documents;
CREATE POLICY "scanned_documents_insert_own"
  ON public.scanned_documents FOR INSERT
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "scanned_documents_update_own" ON public.scanned_documents;
CREATE POLICY "scanned_documents_update_own"
  ON public.scanned_documents FOR UPDATE
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "scanned_documents_delete_own" ON public.scanned_documents;
CREATE POLICY "scanned_documents_delete_own"
  ON public.scanned_documents FOR DELETE
  USING (auth.uid() = user_id);

GRANT SELECT, INSERT, UPDATE, DELETE ON public.scanned_documents TO authenticated, service_role;
