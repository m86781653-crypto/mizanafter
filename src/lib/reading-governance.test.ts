import { expect, test } from 'bun:test';
import { canReplayCapture, captureFailure, differsFromOcr, type CaptureMetadata } from './reading-governance';

const row: CaptureMetadata = {
  client_capture_id: 'capture', owner_user_id: 'user', project_id: 'project',
  retry_count: 1, lifecycle: 'pending', error_class: 'transient_network_error',
};

test('business rejections are permanent even without an HTTP status', () => {
  for (const code of ['READING_DECREASE_REQUIRES_EXCEPTION','METER_IDENTITY_MISMATCH','READING_ALREADY_EXISTS_FOR_DATE']) {
    expect(captureFailure(code)).toBe('permanent_rejection');
  }
  for (let status = 400; status < 500; status++) expect(captureFailure('', status)).toBe('permanent_rejection');
  expect(captureFailure('Failed to fetch')).toBe('transient_network_error');
  expect(captureFailure('Gateway timeout', 504)).toBe('transient_network_error');
});

test('replay requires a bound capture for the same user and project', () => {
  expect(canReplayCapture(row, 'user', 'project')).toBe(true);
  expect(canReplayCapture(row, 'other', 'project')).toBe(false);
  expect(canReplayCapture(row, 'user', 'elsewhere')).toBe(false);
  expect(canReplayCapture({ ...row, client_capture_id: '' }, 'user', 'project')).toBe(false);
  expect(canReplayCapture({ ...row, lifecycle: 'rejected_durable' }, 'user', 'project')).toBe(false);
  expect(canReplayCapture({ ...row, error_class: 'permanent_rejection' }, 'user', 'project')).toBe(false);
});

test('OCR tolerance matches the numeric database boundary', () => {
  expect(differsFromOcr(1000.01,1000)).toBe(false);
  expect(differsFromOcr(1.01,1)).toBe(false);
  expect(differsFromOcr(1000.011,1000)).toBe(true);
  expect(differsFromOcr(0,null)).toBe(true);
});
