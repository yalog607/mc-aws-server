#!/usr/bin/env python3
"""Small local-only Minecraft RCON client; reads the existing server.properties."""
import socket
import struct
from pathlib import Path

PROPERTIES = Path('/opt/minecraft/server.properties')


def properties():
    result = {}
    for line in PROPERTIES.read_text().splitlines():
        if line and not line.startswith('#') and '=' in line:
            key, value = line.split('=', 1)
            value = value.strip()
            # server.properties uses Java properties escaping, including \: and \=.
            import re
            value = re.sub(r'\\u([0-9a-fA-F]{4})|\\(.)',
                lambda m: chr(int(m.group(1), 16)) if m.group(1) else
                {'t': '\t', 'n': '\n', 'r': '\r', 'f': '\f'}.get(m.group(2), m.group(2)), value)
            result[key.strip()] = value
    return result


def exact(sock, length):
    data = b''
    while len(data) < length:
        part = sock.recv(length - len(data))
        if not part:
            raise RuntimeError('RCON connection closed')
        data += part
    return data


def request(sock, request_id, kind, payload):
    body = struct.pack('<ii', request_id, kind) + payload.encode() + b'\0\0'
    sock.sendall(struct.pack('<i', len(body)) + body)
    length = struct.unpack('<i', exact(sock, 4))[0]
    if not 10 <= length <= 1024 * 1024:
        raise RuntimeError('Invalid RCON packet length')
    packet = exact(sock, length)
    response_id, _ = struct.unpack('<ii', packet[:8])
    if response_id != request_id or not packet.endswith(b'\0\0'):
        raise RuntimeError('RCON authentication or response failed')
    return packet[8:-2].decode('utf-8', errors='replace')


def command(text):
    config = properties()
    password = config.get('rcon.password', '')
    if config.get('enable-rcon') != 'true' or not password:
        raise RuntimeError('RCON disabled or password missing')
    with socket.create_connection(('127.0.0.1', int(config.get('rcon.port', '25575'))), timeout=10) as sock:
        request(sock, 1, 3, password)
        response = request(sock, 2, 2, text)
        expected = {'save-off': 'Automatic saving is now disabled',
                    'save-on': 'Automatic saving is now enabled',
                    'save-all flush': 'Saved the game'}
        if text in expected and expected[text] not in response:
            raise RuntimeError(f'Unexpected response to {text}: {response}')
        return response


if __name__ == '__main__':
    import sys
    if len(sys.argv) != 2 or sys.argv[1] not in ('save-off', 'save-all flush', 'save-on', 'list'):
        raise SystemExit('Usage: minecraft_rcon.py {save-off|save-all flush|save-on|list}')
    print(command(sys.argv[1]))
