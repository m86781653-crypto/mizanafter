export interface InterruptionEvidenceUploadIntent {
  id: string;
  object_path: string;
  expected_size: number;
  expected_content_type: string;
}

export interface PendingInterruptionEvidenceUpload {
  intent: InterruptionEvidenceUploadIntent;
  object_exists: boolean;
  object_valid: boolean;
}

export interface ReusableInterruptionEvidenceFile {
  intentId: string;
  file: File;
}

export interface PrepareInterruptionEvidenceUploadInput {
  getPending: () => Promise<PendingInterruptionEvidenceUpload | null>;
  cancel: (intentId: string) => Promise<void>;
  create: () => Promise<InterruptionEvidenceUploadIntent>;
  markStarted: (intentId: string) => Promise<void>;
  upload: (objectPath: string, file: File) => Promise<void>;
  file: File | null;
  reusablePendingFile?: ReusableInterruptionEvidenceFile | null;
}

export async function prepareInterruptionEvidenceUpload(
  input: PrepareInterruptionEvidenceUploadInput,
): Promise<InterruptionEvidenceUploadIntent> {
  const pending = await input.getPending();
  const samePendingFile = Boolean(
    pending &&
    input.file &&
    input.reusablePendingFile?.intentId === pending.intent.id &&
    input.reusablePendingFile.file === input.file,
  );

  if (pending?.object_exists && pending.object_valid && (!input.file || samePendingFile)) {
    return pending.intent;
  }

  if (pending && input.file && samePendingFile && !pending.object_exists) {
    await input.markStarted(pending.intent.id);
    await input.upload(pending.intent.object_path, input.file);
    return pending.intent;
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
  return intent;
}
