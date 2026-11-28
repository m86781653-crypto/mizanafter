export interface InterruptionEvidenceUploadIntent {
  id: string;
  object_path: string;
}

export interface PendingInterruptionEvidenceUpload {
  intent: InterruptionEvidenceUploadIntent;
  object_exists: boolean;
  object_valid: boolean;
}

export interface PrepareInterruptionEvidenceUploadInput {
  getPending: () => Promise<PendingInterruptionEvidenceUpload | null>;
  cancel: (intentId: string) => Promise<void>;
  create: () => Promise<InterruptionEvidenceUploadIntent>;
  markStarted: (intentId: string) => Promise<void>;
  upload: (objectPath: string, file: File) => Promise<void>;
  file: File | null;
}

export async function prepareInterruptionEvidenceUpload(
  input: PrepareInterruptionEvidenceUploadInput,
): Promise<string> {
  const pending = await input.getPending();

  if (pending?.object_exists && pending.object_valid && !input.file) {
    return pending.intent.id;
  }

  if (!input.file) {
    throw new Error('INTERRUPTION_EVIDENCE_CAPTURE_REQUIRED');
  }

  if (pending) {
    await input.cancel(pending.intent.id);
  }

  const intent = await input.create();
  if (!intent.id || !intent.object_path) {
    throw new Error('INTERRUPTION_EVIDENCE_INTENT_INVALID');
  }

  await input.markStarted(intent.id);
  await input.upload(intent.object_path, input.file);
  return intent.id;
}
