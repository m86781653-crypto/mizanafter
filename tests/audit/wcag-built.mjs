// Build with VITE_SUPABASE_URL=https://test.supabase.co and a synthetic anon key.
// node tests/audit/wcag-built.mjs dist /path/to/axe-core/axe.min.js
import assert from 'node:assert/strict';
import { resolve } from 'node:path';
import { chromium } from '@playwright/test';
import { preview } from 'vite';

const port = 4197;
const origin = 'http://127.0.0.1:' + port;
const api = 'https://test.supabase.co';
const user = { id:'00000000-0000-4000-8000-000000008000', aud:'authenticated', role:'authenticated',
  email:'qa@example.test', user_metadata:{}, app_metadata:{} };
const project = { id:'00000000-0000-4000-8000-000000008001', tenant_id:'00000000-0000-4000-8000-000000008002',
  name_ar:'مشروع تجريبي', status:'active', design_capacity:30 };
const operation = {project_id: project.id, production_m3: 25, recorded_consumption_m3: 10,
  water_balance_has_production:true, water_balance_has_consumption:true, data_quality:{water_balance_is_comparable:true}};
const tags = ['wcag2a','wcag2aa','wcag21a','wcag21aa','wcag22aa'];
const violations = [];
const failures = [];
let scans = 0;

async function open(browser, role, path = '/') {
  const identity = role === 'mfa' ? {...user,factors:[{id:'fixture',status:'verified',factor_type:'totp'}]} : user;
  const page = await browser.newPage({ viewport:{width:1440,height:960}, serviceWorkers:'block' });
  page.setDefaultTimeout(7000);
  page.on('pageerror', error => failures.push(error.message));
  await page.routeWebSocket('**/*', () => {});
  await page.route('**/*', async route => {
    const req = route.request();
    const url = new URL(req.url());
    if (url.origin === origin) return route.continue();
    if (url.origin !== api) return route.abort();
    const name = url.pathname.split('/').pop();
    const send = json => route.fulfill({json, headers:{'content-range':'*/0','access-control-expose-headers':'content-range'}});
    if (name === 'user') return send(identity);
    if (name === 'profiles') return send({ id:user.id, email:user.email, full_name:'مدير الاختبار',
      tenant_id:project.tenant_id, project_id:project.id, role:['mfa','change'].includes(role) ? 'project_manager' : role,
      must_change_password:role === 'change' });
    if (name === 'tenants') return send(url.searchParams.has('parent_tenant_id') ? [{id:project.tenant_id}]
      : {id:project.tenant_id,tenant_type:role === 'central_governance' ? 'main_tenant' : 'sub_tenant'});
    if (name === 'projects') return send([project]);
    if (name === 'mizan_central_supervisory_report') return send([{project_id:project.id, project_name:project.name_ar,
      district:'عدن', operation, days:1, report_source:'live', period_closed:false,
      assets:Array.from({length:3},()=>({active:0,down:0,total:0}))}]);
    if (name === 'mizan_governed_report') {
      const args = req.postDataJSON();
      return send({project_id:project.id, report_source:'live', closure_id:null, snapshot_version:null,
        observed_at:'2026-12-20T10:00:00Z', period_start:args.p_period_start,period_end_exclusive:args.p_period_end,
        timezone:'Asia/Aden',report_snapshot:{identity:{project_id:project.id,project_name:project.name_ar},operation,
          maintenance:{},details:{invoices:[],faults:[],workOrders:[],assets:[],interruptions:[]}}});
    }
    if (['mizan_operational_report','mizan_operations_dashboard'].includes(name)) return send(operation);
    return send([]);
  });
  if (role) await page.addInitScript(value => localStorage.setItem('sb-test-auth-token', JSON.stringify(value)), {
    user:identity,access_token:'test-only',refresh_token:'test-only',expires_in:3600,
    expires_at:Math.floor(Date.now()/1000)+3600,token_type:'bearer',
  });
  await page.goto(origin + path);
  await page.addScriptTag({path:resolve(process.argv[3])});
  return page;
}

async function scan(page, route, selector) {
  await page.locator(selector).first().waitFor();
  // SPA navigation does not reset the document's networkidle event.
  await page.waitForFunction(() => !document.querySelector('main')?.innerText.includes('جارٍ تحميل الصفحة'));
  await page.evaluate(() => new Promise(resolve => {
    let timer;
    const observer = new MutationObserver(settle);
    function settle() {
      clearTimeout(timer);
      timer = setTimeout(() => { observer.disconnect(); resolve(); }, 450);
    }
    observer.observe(document.body, {childList:true,subtree:true,characterData:true});
    settle();
  }));
  for (const width of [1440,390]) {
    await page.setViewportSize({width, height:width === 390 ? 844 : 960});
    await page.evaluate(async () => {
      await new Promise(done => requestAnimationFrame(() => requestAnimationFrame(done)));
      await document.fonts.ready;
      await Promise.allSettled(document.getAnimations().filter(a => a.effect.getTiming().iterations !== Infinity).map(a => a.finished));
    });
    const data = await page.evaluate(async tags => {
      const result = await window.axe.run(document, {runOnly:{type:'tag',values:tags}});
      const root = document.querySelector('main') || document.body;
      return {version:result.testEngine.version, text:root.innerText.trim().slice(0,70),
        incomplete:result.incomplete.map(r=>r.id), issues:result.violations.flatMap(rule=>rule.nodes.map(node=>({
          ruleId:rule.id,impact:node.impact,selector:node.target,html:node.html,detail:node.failureSummary,
        })))};
    },tags);
    assert.ok(data.text && !data.text.includes('تعذر تحميل الصفحة') && !data.text.startsWith('جارٍ تحميل الصفحة'),route);
    console.log(JSON.stringify({route,width,...data}));
    violations.push(...data.issues.map(issue=>({route,width,...issue})));
    scans++;
  }
  await page.setViewportSize({width:1440,height:960});
}
const server = await preview({build:{outDir:resolve(process.argv[2])},preview:{host:'127.0.0.1',port,strictPort:true}});
let browser;
try {
  browser = await chromium.launch();
  for (const [route,role,path] of [['login',null,'/'],['onboarding',null,'/onboarding'],['reset',null,'/#type=recovery'],['change','change','/'],['mfa','mfa','/']]) {
    const page = await open(browser,role,path);
    await scan(page,route,role === 'mfa' ? 'input[autocomplete=one-time-code]' : 'input[type=password]');
    if (route === 'login') {
      await page.locator('#login-email').fill(user.email);
      await page.locator('#login-password').fill('synthetic-test-input');
      await scan(page,'login-ready','button[type=submit]:enabled');
    }
    await page.close();
  }
  const routes = {
    project_manager: ['لوحة القيادة','البنية التحتية','المشتركين والعدادات','قراءة العدادات','الفوترة والتحصيل','التشغيل والصيانة',
      'التقارير والتحليلات','تحليل الفاقد وميزان المياه','التكلفة والاستدامة','مستخدمو المشروع','مساعد ميزان','الإعدادات'],
    central_governance:['المشاريع','التقارير والتحليلات'],
    operations_maintenance:['لوحة القيادة'],
  };
  for (const [role,labels] of Object.entries(routes)) {
    const page = await open(browser,role);
    for (const name of labels) {
      const button = page.locator('nav').getByRole('button',{name,exact:true});
      await button.click();
      assert.equal(await button.getAttribute('aria-current'),'page');
      await scan(page,role+'/'+name,'main');
      if (name === 'الإعدادات') {
        await page.getByRole('button',{name:'الأمان وكلمة المرور'}).click();
        await scan(page,role+'/security','main input[type=password]');
      }
    }
    await page.close();
  }
  assert.deepEqual(failures,[]);
  const counts = Object.fromEntries(['critical','serious','moderate','minor'].map(level=>[level,violations.filter(v=>v.impact===level).length]));
  console.log(JSON.stringify({scans,...counts}));
  if (counts.critical || counts.serious) process.exitCode = 1;
} finally {
  await browser?.close();
  await new Promise(done=>server.httpServer.close(done));
}
