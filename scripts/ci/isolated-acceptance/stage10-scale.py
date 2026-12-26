"""Disposable, explicitly opted-in loopback PostgreSQL benchmark.
Creates synthetic fixture tenants via the governed provisioning RPC.
Does not run against production or a shared fixture database.
"""
import concurrent.futures
import json
import os
from pathlib import Path
import statistics
import subprocess
import time

if os.environ.get("MIZAN_ALLOW_LOCAL_TEST_DB") != "1":
    raise SystemExit("Explicit isolated database opt-in required")
if os.environ.get("PGHOST") != "127.0.0.1" or not os.environ.get("MIZAN_STAGE10_DISPOSABLE_DIR"):
    raise SystemExit("Expected isolated loopback database")

def sql(statement):
    start = time.perf_counter()
    result = subprocess.run(
        ["psql", "-X", "-qAt", "-U", "postgres", "-d", "postgres", "-v", "ON_ERROR_STOP=1"],
        input=statement, text=True, capture_output=True, timeout=120,
    )
    return result, (time.perf_counter()-start)*1000

def require(statement):
    result, millis = sql(statement)
    if result.returncode:
        raise RuntimeError("isolated fixture SQL failed: "+result.stderr.splitlines()[0])
    return result.stdout.strip(), millis

actual, _ = require("SHOW data_directory;")
if Path(actual).resolve() != Path(os.environ["MIZAN_STAGE10_DISPOSABLE_DIR"]).resolve():
    raise SystemExit("Not the expected disposable database")
require("""
INSERT INTO public.tenants(id,name_ar,tenant_type,status,parent_tenant_id) VALUES
 ('c1000000-0000-4000-8000-000000000001','Stage10 synthetic central A','main_tenant','active',NULL),
 ('c1000000-0000-4000-8000-000000000002','Stage10 synthetic central B','main_tenant','active',NULL);
INSERT INTO auth.users(id,aud,role,email,raw_user_meta_data) VALUES
 ('c1000000-0000-4000-8000-000000000011','authenticated','authenticated','stage10-a@test.invalid','{}'),
 ('c1000000-0000-4000-8000-000000000012','authenticated','authenticated','stage10-b@test.invalid','{}');
INSERT INTO public.profiles(id,email,full_name,role,tenant_id) VALUES
 ('c1000000-0000-4000-8000-000000000011','stage10-a@test.invalid','Synthetic A','central_governance','c1000000-0000-4000-8000-000000000001'),
 ('c1000000-0000-4000-8000-000000000012','stage10-b@test.invalid','Synthetic B','central_governance','c1000000-0000-4000-8000-000000000002');
""")
roles = ['project_manager','meter_reader','collection_officer','operations_maintenance']
def session(actor, query):
    return f"BEGIN; SET LOCAL ROLE authenticated; SET LOCAL request.jwt.claim.sub='{actor}'; {query}; COMMIT;"
def attempt(i, actor, name):
    users = [{'role':r, 'full_name':'Synthetic '+r, 'email':f'stage10-scale-{i}-{r}@test.invalid'} for r in roles]
    return sql(session(actor, f"SELECT public.mizan_provision_subtenant('{name}',p_project_name_ar=>'Project {i}',p_design_capacity=>0,p_users=>'{json.dumps(users)}'::jsonb) IS NOT NULL"))
def one(i):
    r, ms = attempt(i,"c1000000-0000-4000-8000-000000000011",f"Stage10 test child {i:03}")
    if r.returncode or r.stdout.strip() != "t":
        raise RuntimeError(f"fixture request {i} failed: {r.stderr.splitlines()[0] if r.stderr else 'no result'}")
    return ms
def stats(values):
    return {'n':len(values),'min_ms':round(min(values),2),'median_ms':round(statistics.median(values),2),'p95_ms':round(sorted(values)[max(0, (95*len(values)+99)//100-1)],2),'max_ms':round(max(values),2)}
start=time.perf_counter()
with concurrent.futures.ThreadPoolExecutor(max_workers=8) as pool:
    values=list(pool.map(one,range(100)))
print(json.dumps({'case':'100 governed provisions','workers':8,'wall_seconds':round(time.perf_counter()-start,3),**stats(values)}),flush=True)
foreign, _ = attempt(200,"c1000000-0000-4000-8000-000000000012","Stage10 foreign child")
assert foreign.returncode==0 and foreign.stdout.strip()=="t"
counts,_ = require("""
SELECT count(DISTINCT t.id),count(DISTINCT p.id),count(s.id)
FROM public.tenants t JOIN public.projects p ON p.tenant_id=t.id
JOIN private.subtenant_user_slots s ON s.project_id=p.id
WHERE t.parent_tenant_id='c1000000-0000-4000-8000-000000000001';
""")
assert counts=="100|100|400"
print(json.dumps({'case':'verified fixture counts','central_a_tenants':100,'projects':100,'invitation_slots':400,'central_b_tenants':1}),flush=True)
actor_a="c1000000-0000-4000-8000-000000000011"
actor_b="c1000000-0000-4000-8000-000000000012"
q="SELECT count(*) FROM public.mizan_central_supervisory_report('2025-01-01','2025-02-01')"
timings=[]
for _ in range(10):
    rows,ms=require(session(actor_a,q))
    assert rows=="100",rows
    timings.append(ms)
print(json.dumps({'case':'central report 100 projects, zero business records (sparse fixtures)','returned_rows':100,**stats(timings)}),flush=True)
rows,_=require(session(actor_b,q))
assert rows=="1"
print(json.dumps({'case':'foreign central report only own child','returned_rows':1}),flush=True)
foreign_id,_=require("SELECT p.id FROM public.projects p JOIN public.tenants t ON t.id=p.tenant_id WHERE t.parent_tenant_id='c1000000-0000-4000-8000-000000000002'")
rows,_=require(session(actor_a,f"SELECT count(*) FROM public.mizan_central_supervisory_report('2025-01-01','2025-02-01','{foreign_id}'::uuid)"))
assert rows=="0"
print(json.dumps({'case':'explicit foreign project report denied','returned_rows':0}),flush=True)
with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
    jobs=[pool.submit(attempt,300,actor_a,"Stage10 duplicate"),pool.submit(attempt,301,actor_a," stage10 DUPLICATE ")]
    results=[job.result()[0] for job in jobs]
assert sum(r.returncode==0 and r.stdout.strip()=="t" for r in results)==1
assert sum(r.returncode!=0 for r in results)==1
counts,_=require("SELECT count(*) FROM public.tenants WHERE parent_tenant_id='c1000000-0000-4000-8000-000000000001' AND lower(trim(name_ar))='stage10 duplicate'")
assert counts=='1'
print(json.dumps({'case':'concurrent normalized duplicate prevention','requests':2,'success':1,'rejected':1,'stored_tenants':1}),flush=True)
