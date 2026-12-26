"""Only loopback HTTP; report HTTP status and known diagnostic enums."""
import json, os, pathlib, re, urllib.request, urllib.error, urllib.parse, subprocess
root=os.environ['API_URL']
assert urllib.parse.urlsplit(root).hostname in ('127.0.0.1','localhost')
key=os.environ['LOCAL_PUBLIC_API_KEY']
def req(path, data, headers):
    request=urllib.request.Request(root+path,data=data,headers=headers,method='POST')
    try:
        with urllib.request.urlopen(request,timeout=75) as r: return r.status,r.read(2048)
    except urllib.error.HTTPError as e: return e.code,e.read(2048)
    except Exception: return 0,b''
s,b=req('/auth/v1/token?grant_type=password',json.dumps({'email':'a3-alpha@test.invalid','password':'A3IsolatedOnly#Run463165#2026'}).encode(),{'apikey':key,'Content-Type':'application/json'})
report={'auth_status':s}
if s==200:
    token=json.loads(b)['access_token']
    auth={'apikey':key,'Authorization':'Bearer '+token}
    status,body=req('/functions/v1/mizan-ocr-transport-probe',pathlib.Path('tests/fixtures/governed-tls-probe.png').read_bytes(),{**auth,'Content-Type':'application/octet-stream'})
    report['probe_status']=status
    try:
        o=json.loads(body)
        for field in ('stage','category','untrusted','wrong_hostname','positive_status','positive_error','observation_match','passed'):
            v=o.get(field)
            if isinstance(v,(bool,int)) or isinstance(v,str) and re.fullmatch(r'[A-Z_]{1,40}',v): report[field]=v
        # Enumerated gateway error shapes only.
        msg=str(o.get('message','')).lower()
        report['gateway_message_class']='JWT' if 'jwt' in msg else 'BOOT' if 'boot' in msg else 'NOT_FOUND' if 'not found' in msg else 'OTHER' if msg else 'NONE'
    except Exception: report['gateway_message_class']='NON_JSON'
    # No mutation: validate handler transport and auth with invalid syntactic kind.
    st,body=req('/functions/v1/mizan-subscriber-capture',b'{"kind":"ci_invalid_probe"}',{**auth,'Content-Type':'application/json'})
    report['handler_status']=st
    try:
        code=json.loads(body).get('error')
        if isinstance(code,str) and re.fullmatch(r'[A-Z_]{1,80}',code): report['handler_error']=code
    except Exception: pass
# Inspect only a bounded list of failure categories; never publish runtime raw logs.
ps=subprocess.check_output(['docker','ps','--filter','name=supabase_edge_runtime_','--format','{{.ID}}'],text=True).splitlines()
if len(ps)==1:
    logs=subprocess.run(['docker','logs','--tail','180',ps[0]],capture_output=True,text=True)
    content=logs.stdout+'\n'+logs.stderr
    report['runtime_log_signals']=[k for k,p in {'CLIENT_API':r'createHttpClient.*(?:not a function|not supported)|unstable.*HttpClient','CERTIFICATE':r'certificate|unknownissuer|notvalidforname','DNS':r'dns error|failed to lookup','BOOT':r'boot error|worker boot|failed to boot','JWT':r'invalid jwt|failed.*jwt|jwt.*verify','ENV':r'CI worker trust missing|ENV_MISSING','MODULE':r'module not found|failed to load module|cannot resolve','NETWORK':r'connection refused|network unreachable'}.items() if re.search(p,content,re.I)]
out=pathlib.Path(os.environ['RUNNER_TEMP'])/'mizan-evidence'/'edge-runtime-diagnostic.json'
out.write_text(json.dumps(report,indent=2))
print(json.dumps(report))
raise SystemExit(0 if report.get('probe_status')==200 and report.get('passed') is True and report.get('handler_status')==400 and report.get('handler_error')=='INVALID_CAPTURE_KIND' else 1)
