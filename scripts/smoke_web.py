from pathlib import Path
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
import threading, functools, os, argparse
from playwright.sync_api import sync_playwright
repo = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument('--capture', action='store_true', help='Save public UI screenshots without user data')
args = parser.parse_args()
shots=repo/'docs'/'screenshots'
if args.capture: shots.mkdir(parents=True,exist_ok=True)
class Handler(SimpleHTTPRequestHandler):
    def do_GET(self):
        if self.path in ['/login','/register']: self.path='/index.html'
        return super().do_GET()
    def log_message(self,*args): pass
server=ThreadingHTTPServer(('127.0.0.1',0),functools.partial(Handler,directory=repo/'dist'))
threading.Thread(target=server.serve_forever,daemon=True).start()
base = f'http://127.0.0.1:{server.server_port}'
with sync_playwright() as p:
    browser=p.chromium.launch(executable_path=os.environ.get('PLAYWRIGHT_CHROMIUM_EXECUTABLE'),headless=True,args=['--no-sandbox','--disable-dev-shm-usage'])
    page=browser.new_page(viewport={'width':1270,'height':850},device_scale_factor=1)
    page.on('pageerror',lambda err: print('pageerror',err))
    def handler(route):
        if route.request.url.startswith(base + '/'):
            route.continue_()
        elif route.request.url.startswith('http://127.0.0.1:59999/rest/v1/profiles'):
            route.fulfill(status=200,headers={'Access-Control-Allow-Origin':'*','Access-Control-Allow-Headers':'*','Access-Control-Allow-Methods':'GET,OPTIONS'},json=[])
        else:
            route.abort()
    page.route('**/*',handler)
    # No production requests are permitted, even when a build was created with
    # production credentials. Build with the documented dummy URL anyway.
    page.goto(base + '/',wait_until='domcontentloaded')
    page.get_by_role('heading', name='Sustainable E-Waste Management for a Better Future').wait_for(timeout=12000)
    if args.capture: page.screenshot(path=shots/'landing.png')
    page.get_by_role('link',name='Login',exact=True).first.click()
    page.get_by_role('heading',name='Sign in to your account').wait_for(timeout=10000)
    if args.capture: page.screenshot(path=shots/'login.png')
    assert page.get_by_text('Email address', exact=True).is_visible()
    assert page.get_by_text('Password', exact=True).is_visible()
    print('Verified local landing screen -> login navigation (mocked read-only database connection, no auth submission).')
    browser.close()
