from playwright.sync_api import sync_playwright
from pathlib import Path
with sync_playwright() as w:
 browser=w.chromium.launch(channel='msedge',headless=True)
 p=browser.new_page(viewport={'width':375,'height':920})
 errors=[]
 p.on('pageerror',lambda e: errors.append(str(e)))
 p.on('requestfailed',lambda r:errors.append(r.url))
 p.goto(Path(__file__).with_name('palco.html').resolve().as_uri()+'#05-05')
 assert p.locator('#num').inner_text().startswith('05-05')
 p.click('#play');p.wait_for_timeout(150);p.click('#play')
 slider=p.locator('input[type=range]')
 v=int(slider.input_value());assert 0<v<1000
 p.wait_for_timeout(80);assert v==int(slider.input_value())
 p.click('#play');p.wait_for_function('v===1')
 p.click('#rev');p.wait_for_function('v===0')
 p.click('#error');p.wait_for_function('v===1')
 p.click('#action');p.wait_for_function('v===1')
 p.locator('figure').screenshot(path=str(Path.home()/'AppData/Local/Temp/segundamente-palco-rosto.png'))
 p.check('input[type=checkbox]');p.click('#rev');assert slider.input_value()=='0'
 p.click('#play');assert slider.input_value()=='1000'
 p.uncheck('input[type=checkbox]')
 result=(p.evaluate("""async()=>{let seen=new Set,overflow=[];
 for(let i=0;i<rows.length;i++){select(i);await Promise.all([$('#base').decode(),$('#alt').decode()]);seen.add(rows[i][6]);
 for(let t of [0,.3,.6,1]){draw(t);if(svg.innerHTML.includes('NaN'))throw Error(i);for(let el of svg.querySelectorAll('text')){let b=el.getBBox();if(b.x<0||b.x+b.width>390)overflow.push(i)}}
 mode(true);draw(1);if($('#alt').style.opacity!=='1')throw Error(i);draw(0)}
 return [rows.length,seen.size,[...new Set(overflow)]]}"""))
 print(result)
 assert result==[115,27,[]]
 for width in [320,375,728]:
  p.set_viewport_size({'width':width,'height':900})
  assert p.evaluate('document.documentElement.scrollWidth<=innerWidth')
 assert not errors,errors[:3]
 print('PASS')
 browser.close()