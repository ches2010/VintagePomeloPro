#!/usr/bin/env python3
"""远程构建代理：让助手能在你的 Linux 机器上跑构建并读日志。

启动（在 Linux 机器上）：
    python3 scripts/remote-build-agent.py --port 3900 --token <你的口令> --work ~/vpp-build

接口：
    GET  /health
    POST /exec    {"cmd": "bash scripts/local-build-setup.sh", "timeout": 600}
                  {"cmd": "...", "background": true, "log": "build.log"}
    GET  /tail?log=build.log&offset=0

安全：必须带 token（请求头 X-Token 或 ?token=）；命令在 --work 目录执行；
后台任务的输出追加到 log 文件。只在你信任的网络里暴露端口。
"""
import argparse
import json
import os
import subprocess
import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs

TOKEN = ''
WORK = ''
MAX_OUTPUT = 200_000
LOCK = threading.Lock()


def run(cmd, timeout):
    try:
        p = subprocess.run(cmd, shell=True, cwd=WORK, timeout=timeout,
                           stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        return {'exit': p.returncode, 'stdout': p.stdout[-MAX_OUTPUT:], 'stderr': p.stderr[-MAX_OUTPUT:]}
    except subprocess.TimeoutExpired as e:
        return {'exit': -1, 'stdout': (e.stdout or b'').decode()[-MAX_OUTPUT:] if isinstance(e.stdout, bytes) else '',
                'stderr': 'timeout after %ss' % timeout}


class Handler(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        pass

    def _send(self, code, payload):
        body = json.dumps(payload, ensure_ascii=False).encode('utf-8')
        self.send_response(code)
        self.send_header('Content-Type', 'application/json; charset=utf-8')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def _authorized(self, query):
        token = self.headers.get('X-Token') or query.get('token', [''])[0]
        return token == TOKEN

    def do_GET(self):
        url = urlparse(self.path)
        query = parse_qs(url.query)
        if not self._authorized(query):
            return self._send(401, {'error': 'bad token'})
        if url.path == '/health':
            return self._send(200, {'ok': True, 'work': WORK})
        if url.path == '/tail':
            log = query.get('log', [''])[0]
            offset = int(query.get('offset', ['0'])[0])
            if not log or '/' in log or log.startswith('.'):
                return self._send(400, {'error': 'bad log name'})
            path = os.path.join(WORK, log)
            if not os.path.isfile(path):
                return self._send(404, {'error': 'log not found'})
            with open(path, 'r', encoding='utf-8', errors='replace') as f:
                f.seek(offset)
                data = f.read(MAX_OUTPUT)
            return self._send(200, {'offset': offset, 'size': os.path.getsize(path),
                                    'content': data})
        return self._send(404, {'error': 'not found'})

    def do_POST(self):
        url = urlparse(self.path)
        query = parse_qs(url.query)
        if not self._authorized(query):
            return self._send(401, {'error': 'bad token'})
        if url.path != '/exec':
            return self._send(404, {'error': 'not found'})
        length = int(self.headers.get('Content-Length', '0'))
        try:
            req = json.loads(self.rfile.read(length) or b'{}')
        except json.JSONDecodeError:
            return self._send(400, {'error': 'bad json'})
        cmd = req.get('cmd', '')
        if not cmd:
            return self._send(400, {'error': 'empty cmd'})
        timeout = int(req.get('timeout', 600))
        if req.get('background'):
            log = req.get('log', 'build.log')
            if not log or '/' in log or log.startswith('.'):
                return self._send(400, {'error': 'bad log name'})
            path = os.path.join(WORK, log)
            with LOCK:
                p = subprocess.Popen(cmd, shell=True, cwd=WORK,
                                     stdout=open(path, 'ab'), stderr=subprocess.STDOUT,
                                     start_new_session=True)
            return self._send(200, {'pid': p.pid, 'log': log, 'background': True})
        return self._send(200, run(cmd, timeout))


def main():
    global TOKEN, WORK
    ap = argparse.ArgumentParser()
    ap.add_argument('--port', type=int, default=3900)
    ap.add_argument('--token', required=True)
    ap.add_argument('--work', default=os.path.expanduser('~/vpp-build'))
    args = ap.parse_args()
    TOKEN = args.token
    WORK = os.path.abspath(os.path.expanduser(args.work))
    os.makedirs(WORK, exist_ok=True)
    print('remote-build-agent listening on 0.0.0.0:%d, work=%s' % (args.port, WORK))
    ThreadingHTTPServer(('0.0.0.0', args.port), Handler).serve_forever()


if __name__ == '__main__':
    sys.exit(main())
