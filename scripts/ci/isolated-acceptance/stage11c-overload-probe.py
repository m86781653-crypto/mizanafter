"""Only loopback PostgREST, ephemeral synthetic JWTs, no credential output."""
import base64, hashlib, hmac, json, sys, time, urllib.request, urllib.error
secret=sys.stdin.buffer.read()
assert len(secret)==64
def jwt(uid):
    enc=lambda b:base64.urlsafe_b64encode(b).rstrip(b'=')
    h=enc(b'{"alg":"HS256","typ":"JWT"}')+b'.'+enc(json.dumps({"role":"authenticated","sub":uid,"exp":int(time.time())+120}).encode())
    return (h+b'.'+enc(hmac.new(secret,h,hashlib.sha256).digest())).decode()
root="http://127.0.0.1:55442"
opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
for _ in range(40):
    try:
        opener.open(root,timeout=1).close();break
    except (urllib.error.URLError,TimeoutError):time.sleep(.25)
else:raise RuntimeError("local PostgREST unavailable")
uid="00000000-0000-4000-8000-000000009009"
missing="00000000-0000-4000-8000-000000009099"
cases=[("legacy_payment","mizan_record_payment",{"p_invoice_id":missing,"p_amount":1,"p_payment_method":"cash","p_reference_number":None,"p_notes":None}),("legacy_work_order","mizan_update_work_order_status",{"p_work_order_id":"00000000-0000-4000-8000-000000009098","p_status":"in_progress"})]
for label,name,body in cases:
    req=urllib.request.Request(root+"/rpc/"+name,data=json.dumps(body).encode(),headers={"Content-Type":"application/json","Authorization":"Bearer "+jwt(uid if label=="legacy_payment" else "00000000-0000-4000-8000-000000009007")})
    try:
        with opener.open(req,timeout=5) as response:
            status=response.status; data=json.load(response)
    except urllib.error.HTTPError as exc:
        status=exc.code;data=json.load(exc)
    print(label,"HTTP",status,"code",data.get("code") if isinstance(data,dict) else None)
    if status!=300 or data.get("code")!="PGRST203":raise AssertionError("unexpected overload routing result")
