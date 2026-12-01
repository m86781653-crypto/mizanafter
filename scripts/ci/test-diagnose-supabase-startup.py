#!/usr/bin/env python3
import importlib.util, json, unittest
from pathlib import Path
from unittest.mock import patch
p=Path(__file__).with_name("diagnose-supabase-startup.py")
s=importlib.util.spec_from_file_location("diag",p); m=importlib.util.module_from_spec(s); s.loader.exec_module(m)
class DiagnosticTests(unittest.TestCase):
 def test_signatures_are_counted_not_echoed(self):
  x=m.counts("failed to pull image\ncontext deadline exceeded\nfatal opaque")
  self.assertEqual(x["category_counts"]["image_pull_or_registry"],1)
  self.assertEqual(x["category_counts"]["network_or_dns"],1)
  self.assertEqual(x["signature_counts"]["context_deadline_exceeded"],1)
  self.assertEqual(x["unclassified_error_line_count"],1)
  self.assertNotIn("failed to pull",str(x))
 def test_signature_service_correlation_is_allowlisted(self):
  x=m.counts("Error: toomanyrequests while pulling kong image")
  self.assertEqual(x["service_signature_counts"]["registry_rate_limited"]["kong"],1)
  self.assertNotIn("tenant-alpha",str(x))
 def test_service_allowlist(self):
  self.assertEqual(m.service_name({"com.docker.compose.service":"db"}),"db")
  self.assertEqual(m.service_name({"com.docker.compose.service":"tenant-alpha"}),"unknown_service")
 def test_snapshot_excludes_ids_images_and_env(self):
  item=[{"Config":{"Labels":{"com.docker.compose.service":"auth"},"Env":["SECRET=hidden"]},"State":{"Status":"exited","ExitCode":1,"OOMKilled":False,"Error":""},"RestartCount":2}]
  class R:
   def __init__(self,code,out="",err=""): self.returncode=code; self.stdout=out; self.stderr=err
  with patch.object(m,"docker",side_effect=[R(0,"container-id\n"),R(0,json.dumps(item)),R(0,"fatal error")]):
   result=m.snapshot()
  self.assertEqual(result["services"][0]["service"],"auth")
  self.assertEqual(result["services"][0]["state"],"exited")
  self.assertNotIn("container-id",str(result)); self.assertNotIn("SECRET",str(result)); self.assertNotIn("hidden",str(result))
if __name__=="__main__": unittest.main()
