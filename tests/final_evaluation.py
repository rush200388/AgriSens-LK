"""Collect measured evaluation metrics and test local AgriSense services.
Uses only the Python standard library. No model training or project modification.
Optional test-account checks create two fictional accounts and leave them in the
local database. Never exports their tokens, usernames, passwords or records.
"""
import argparse
import csv
import datetime as dt
import json
import math
from pathlib import Path
import secrets
import urllib.error
import urllib.request
import uuid
import zipfile

CROPS = ("Tomato", "Potato", "Rice", "Chilli")
FILE_MAP = {
    "Tomato": ("lab_metrics_v2.json", "field_metrics_v2.json"),
    **{c: (f"multi_models/{c.lower()}/metrics.json", f"multi_models/{c.lower()}/field_metrics.json")
       for c in CROPS[1:]},
}
AI = "http://127.0.0.1:8000"
API = "http://127.0.0.1:8080"
# No redirect or proxy: all checks stay on the designated local services.
class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None

OPENER = urllib.request.build_opener(urllib.request.ProxyHandler({}), NoRedirect())


def request(base, path, method="GET", token=None, body=None):
    headers = {"Accept": "application/json"}
    if token:
        headers["Authorization"] = "Bearer " + token
    if body is not None:
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(
        base + path, data=json.dumps(body).encode("utf-8") if body is not None else None,
        headers=headers, method=method
    )
    try:
        with OPENER.open(req, timeout=20) as r:
            raw = r.read(2_000_000)
            return r.status, json.loads(raw) if raw else None
    except urllib.error.HTTPError as exc:
        return exc.code, None
    except (OSError, ValueError, urllib.error.URLError):
        return None, None


def require(ok):
    if not ok:
        raise AssertionError("Expected response or condition did not match")


def valid_num(v):
    return isinstance(v, (int, float)) and not isinstance(v, bool) and math.isfinite(v)


def metric_summary(data):
    labels = data["labels"]
    cm = data["confusion_matrix"]
    n = len(labels)
    require(n >= 2 and len(set(labels)) == n and all(isinstance(x, str) for x in labels))
    require(isinstance(cm, list) and len(cm) == n)
    require(all(isinstance(row, list) and len(row) == n for row in cm))
    require(all(type(v) is int and v >= 0 for row in cm for v in row))
    samples = sum(map(sum, cm))
    require(samples > 0 and type(data["samples"]) is int and data["samples"] == samples)
    correct = sum(cm[i][i] for i in range(n))
    accuracy = correct / samples
    require(valid_num(data["raw_accuracy"]) and abs(data["raw_accuracy"] - accuracy) < 0.000001)
    coverage = data.get("confidence_coverage", data.get("coverage"))
    accepted = data.get("accepted_accuracy")
    require(valid_num(coverage) and 0 <= coverage <= 1)
    accepted_count = round(coverage * samples)
    require(abs(accepted_count / samples - coverage) < 0.000001)
    if accepted_count:
        require(valid_num(accepted) and 0 <= accepted <= 1)
        accepted_correct = round(accepted * accepted_count)
        require(abs(accepted_correct / accepted_count - accepted) < 0.000001)
        require(accepted_correct <= correct and accepted_count-accepted_correct <= samples-correct)
    else:
        require(accepted is None)
        accepted_correct = 0
    rows = []
    for i, label in enumerate(labels):
        tp = cm[i][i]
        support = sum(cm[i])
        predicted = sum(row[i] for row in cm)
        precision = tp / predicted if predicted else 0.0
        recall = tp / support if support else 0.0
        f1 = 2*precision*recall/(precision+recall) if precision+recall else 0.0
        rows.append(dict(label=label, support=support, predicted=predicted,
                         precision=precision, recall=recall, f1=f1))
    # Exclude zero-truth classes from macro averages; report exactly which are absent.
    represented = [r for r in rows if r["support"] > 0]
    return dict(samples=samples, correct=correct, raw_accuracy=accuracy,
                macro_precision=sum(r["precision"] for r in represented)/len(represented),
                macro_recall=sum(r["recall"] for r in represented)/len(represented),
                macro_f1=sum(r["f1"] for r in represented)/len(represented),
                weighted_f1=sum(r["support"]*r["f1"] for r in rows)/samples,
                coverage=coverage, accepted_count=accepted_count,
                accepted_correct=accepted_correct, deferred_count=samples-accepted_count,
                accepted_accuracy=accepted, absent_classes=[r["label"] for r in rows if not r["support"]],
                per_class=rows, labels=labels, confusion_matrix=cm)


def read_metrics(ai_dir, out):
    results = []
    for crop in CROPS:
        for kind, relative in zip(("held-out", "field"), FILE_MAP[crop]):
            path = ai_dir / relative
            entry = {"crop": crop, "test_set": kind, "source_file": relative}
            if not path.is_file():
                entry.update(status="Not available")
            else:
                try:
                    data = json.loads(path.read_text(encoding="utf-8-sig"))
                    summary = metric_summary(data)
                    label_path = ai_dir / ("labels_v2.json" if crop=="Tomato" else f"multi_models/{crop.lower()}/labels.json")
                    if label_path.is_file():
                        require(json.loads(label_path.read_text(encoding="utf-8-sig")) == summary["labels"])
                    entry.update(status="Measured", **summary)
                    prefix=f"{crop.lower()}_{kind}"
                    with (out / f"{prefix}_confusion_matrix.csv").open("w", encoding="utf-8", newline="") as f:
                        w = csv.writer(f)
                        w.writerow(["True / predicted", *summary["labels"]])
                        w.writerows([label, *row] for label, row in zip(summary["labels"], summary["confusion_matrix"]))
                    with (out / f"{prefix}_per_class.csv").open("w", encoding="utf-8", newline="") as f:
                        w = csv.DictWriter(f, fieldnames=["label","support","predicted","precision","recall","f1"])
                        w.writeheader()
                        w.writerows(summary["per_class"])
                    # Keep the numeric source evidence without exporting absolute paths
                    # or any other arbitrary extra fields from the input JSON.
                    cleaned={k:data[k] for k in ("samples","raw_accuracy","labels","confusion_matrix","accepted_accuracy","coverage","confidence_coverage") if k in data}
                    (out / f"{prefix}_source_metrics.json").write_text(json.dumps(cleaned, indent=2),encoding="utf-8")
                except (AssertionError, ValueError, TypeError, KeyError, OSError):
                    entry = {"crop": crop, "test_set": kind, "source_file": relative,
                             "status": "Invalid metrics - check source file"}
            results.append(entry)
    return results


def backend_tests(with_accounts):
    rows, tokens = [], []
    def test(test_id, description, fn):
        try:
            fn()
            status = "PASS"
        except Exception:
            status = "FAIL"
        rows.append(dict(id=test_id, test=description, result=status))
        print(f"{test_id} {status}: {description}")
        return status == "PASS"
    def skip(test_id, description):
        rows.append(dict(id=test_id,test=description,result="NOT RUN"))
        print(f"{test_id} NOT RUN: {description}")
    def healthy(base,path):
        code,data=request(base,path)
        require(code==200 and isinstance(data, dict) and data.get("status")=="ok")
        return data
    api_ok=test("API01","Spring Boot and PostgreSQL health",lambda: healthy(API,"/api/health"))
    def ai_check():
        data=healthy(AI,"/health")
        require(set(CROPS).issubset(data.get("available_crops",[])))
        require(all(c in data.get("crop_classes",{}) for c in CROPS))
    test("AI01","Python service loads all four crop models",ai_check)
    def status(code,path,method="GET",token=None,body=None):
        actual,data=request(API,path,method,token,body)
        require(actual==code)
        return data
    test("API02","Anonymous officer dashboard denied (401)",lambda: status(401,"/api/officer/dashboard"))
    test("API03","Anonymous farmer state denied (401)",lambda: status(401,"/api/farm/state"))
    test("API04","Anonymous detection history denied (401)",lambda: status(401,"/api/detections"))
    names=[
        ("AUTH01","Public registration creates FARMER only"),
        ("AUTH02","Incorrect password denied (401)"),
        ("AUTH03","Farmer cannot open officer dashboard (403)"),
        ("AUTH04","Farmer can read bilingual officer guidance"),
        ("SYNC01","Save crop, task and follow-up to database and reload"),
        ("SYNC02","Second farmer cannot read first farmer's records"),
        ("SYNC03","Stale revision rejected (409)"),
        ("SYNC04","Invalid data rejected (400) without overwrite"),
        ("AUTH05","Logout revokes token (401)"),
        ("AUTH06","Correct password login and saved record persistence"),
    ]
    if not with_accounts or not api_ok:
        for i,desc in names:skip(i,desc)
        return rows
    # Explicit --with-test-accounts opt-in. Use only generated fake accounts.
    a,b,auth,auth_b,password=None,None,None,None,None
    name="finaltest_"+uuid.uuid4().hex[:12]
    password=secrets.token_urlsafe(30)+"!a1"
    def register():
        nonlocal a,auth
        a=status(201,"/api/auth/register","POST",body=dict(username=name,name="Fictional test farmer",password=password))
        require(isinstance(a,dict) and isinstance(a.get("token"),str))
        auth=a["token"];tokens.append(auth)
        require(a.get("role")=="FARMER")
    def new_second():
        nonlocal b,auth_b
        b=status(201,"/api/auth/register","POST",body=dict(username="finaltest_"+uuid.uuid4().hex[:12],name="Fictional test farmer",password=secrets.token_urlsafe(30)+"!b2"))
        require(isinstance(b,dict) and isinstance(b.get("token"),str))
        auth_b=b["token"];tokens.append(auth_b)
        require(b.get("role")=="FARMER")
    today=dt.date.today().isoformat()
    farm=dict(crops=[dict(name="Tomato",plot="Fictional test plot",date=today)],
              tasks=[dict(title="Inspect test crop",date=today,done=False)],
              records=[dict(crop="Tomato",label="Synthetic test record",date=today,demo=True,confidence=.8,note="Synthetic follow-up")])
    body={"revision":0,"state":json.dumps(farm)}
    def check_saved(token):
        saved=status(200,"/api/farm/state",token=token)
        require(saved["revision"]==1 and json.loads(saved["state"])==farm)
    def save():
        require(status(200,"/api/farm/state",token=auth)["revision"]==0)
        require(status(200,"/api/farm/state","PUT",auth,body)["revision"]==1)
        check_saved(auth)
    def isolation():
        new_second()
        x=status(200,"/api/farm/state",token=auth_b)
        require(x["revision"]==0 and json.loads(x["state"])==dict(crops=[],tasks=[],records=[]))
    def guidance():
        g=status(200,"/api/guidance",token=auth)
        require(isinstance(g.get("en"),str) and bool(g["en"].strip()) and isinstance(g.get("si"),str) and bool(g["si"].strip()))
    def invalid():
        status(400,"/api/farm/state","PUT",auth,{"revision":1,"state":'{"crops":"invalid","tasks":[],"records":[]}'})
        check_saved(auth)
    def logout():
        status(204,"/api/auth/logout","POST",auth)
        status(401,"/api/guidance",token=auth)
    def login():
        l=status(200,"/api/auth/login","POST",body=dict(username=name,password=password))
        require(isinstance(l.get("token"),str))
        token=l["token"];tokens.append(token)
        require(l.get("role")=="FARMER")
        check_saved(token)
    try:
        if not test(*names[0],register):
            for i,desc in names[1:]:skip(i,desc)
            return rows
        test(*names[1],lambda: status(401,"/api/auth/login","POST",body=dict(username=name,password=password+"wrong")))
        test(*names[2],lambda: status(403,"/api/officer/dashboard",token=auth))
        test(*names[3],guidance)
        synced=test(*names[4],save)
        test(*names[5],isolation)
        if synced:
            test(*names[6],lambda: status(409,"/api/farm/state","PUT",auth,body))
            test(*names[7],invalid)
        else:
            for i,desc in names[6:8]:skip(i,desc)
        test(*names[8],logout)
        if synced:test(*names[9],login)
        else:skip(*names[9])
    finally:
        for token in tokens:
            request(API,"/api/auth/logout","POST",token=token)
    return rows


def percent(v):
    return "N/A" if v is None else f"{v*100:.2f}%"


def write_report(path, results, tests):
    lines=["# AgriSense LK - Measured evaluation",
           "",f"Collected: {dt.datetime.now().astimezone().isoformat(timespec='seconds')}",
           "", "## AI performance (held-out source images versus independent field sets)",
           "", "| Crop | Test set | Status | N | Raw accuracy | Macro precision | Macro recall | Macro F1 | Weighted F1 | Coverage | Accepted accuracy |",
           "|---|---|---|---:|---:|---:|---:|---:|---:|---:|---:|"]
    for r in results:
        values=[r["crop"],r["test_set"],r["status"]]
        if r["status"]=="Measured":
            values+=[str(r["samples"])]+[percent(r[k]) for k in ("raw_accuracy","macro_precision","macro_recall","macro_f1","weighted_f1","coverage","accepted_accuracy")]
        else: values+=["--"]*8
        lines.append("| "+" | ".join(values)+" |")
    lines+=["","Accuracy is based on the full raw confusion matrix (rows true, columns predicted). Macro averages use classes with actual test samples. Per-class files include all classes with zero-denominator precision/recall set to zero. Accepted accuracy applies only to accepted predictions; coverage is their fraction of all images. Scores are not calibrated certainty. Held-out images are not independent Sri Lankan field validation. A field metrics file is only as independent and correctly labelled as the photos supplied.",""]
    for r in results:
        if r["status"]=="Measured":
            lines.append(f"- {r['crop']} / {r['test_set']}: {r['correct']} of {r['samples']} raw correct; {r['accepted_count']} accepted ({r['accepted_correct']} correct), {r['deferred_count']} deferred/unsupported.")
            if r["absent_classes"]:lines.append("  Test set without actual samples for: "+", ".join(r["absent_classes"]))
    lines+=["","## Local integration checks","","| ID | Check | Outcome |","|---|---|---|"]
    lines += [f"| {t['id']} | {t['test']} | {t['result']} |" for t in tests]
    lines+=["","These results cover local API/DB/model availability checks only. They do not prove Android UI operation, clinical/agronomic diagnosis, or production security. Complete the manual checklist separately. No fabricated or assumed PASS results.",""]
    path.write_text("\n".join(lines),encoding="utf-8")


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ai-dir",required=True,type=Path)
    parser.add_argument("--with-test-accounts",action="store_true",help="Create two fictional test farmers; records stay in local DB.")
    parser.add_argument("--output",type=Path,default=Path.cwd())
    args=parser.parse_args()
    if not args.ai_dir.is_dir():
        parser.error("AI folder not found. Specify the directory containing train_v2.py.")
    uid=dt.datetime.now().strftime("%Y%m%d_%H%M%S")+"_"+uuid.uuid4().hex[:6]
    out=args.output.resolve()/("AgriSense_Evidence_"+uid)
    out.mkdir(parents=True,exist_ok=False)
    results=read_metrics(args.ai_dir,out)
    tests=backend_tests(args.with_test_accounts)
    (out/"evaluation_results.json").write_text(json.dumps(dict(model_evaluation=results,local_api_tests=tests),indent=2),encoding="utf-8")
    write_report(out/"evaluation_report.md",results,tests)
    zipped=out.with_suffix(".zip")
    with zipfile.ZipFile(zipped,"w",compression=zipfile.ZIP_DEFLATED) as z:
        for f in sorted(out.iterdir()):
            z.write(f,arcname=f.name)
    print("\nEvaluation files:",out)
    print("UPLOAD THIS ZIP:",zipped)
    print("PASS:",sum(t["result"]=="PASS" for t in tests),"FAIL:",sum(t["result"]=="FAIL" for t in tests),"NOT RUN:",sum(t["result"]=="NOT RUN" for t in tests))
    print("Model files measured:",sum(r["status"]=="Measured" for r in results),"of",len(results),"(including optional field evaluation)")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
