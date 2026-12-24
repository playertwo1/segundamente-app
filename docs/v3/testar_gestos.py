from playwright.sync_api import sync_playwright
from pathlib import Path
with sync_playwright() as w:
 b=w.chromium.launch(channel='msedge',headless=True)
 p=b.new_page(viewport={'width':375,'height':900})
 errors=[]
 p.on('pageerror',lambda e:errors.append(str(e)))
 p.goto(Path('docs/v3/gestos.html').resolve().as_uri())
 for i in range(8):
  p.locator('nav button').nth(i).click()
  p.click('#run');p.wait_for_timeout(95);p.click('#run')
  s=p.locator('input[type=range]');v=s.input_value();assert 0<int(v)<1000
  p.wait_for_timeout(60);assert s.input_value()==v
  p.click('#run');p.wait_for_timeout(80);p.click('#run');assert int(s.input_value())>int(v)
  r=p.locator('canvas').bounding_box();p.mouse.move(r['x']+10,r['y']+40);p.mouse.down();p.mouse.move(r['x']+r['width']*.65,r['y']+40);p.mouse.up();assert 635<int(s.input_value())<665
  p.click('#back');p.check('input[type=checkbox]');p.click('#run');assert s.input_value()=='1000';p.uncheck('input[type=checkbox]')
 assert not errors,errors
 print('PASS 8')
 b.close()