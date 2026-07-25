#!/usr/bin/env python3
"""Fail-closed structural and source audit for the publication repository."""
from __future__ import annotations
import argparse,hashlib,json,re
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
REQUIRED_TOP={'documentation','extracted','original','src','tools','.gitignore','Makefile','NOTICE.md','README.md','build.ps1','build.sh','requirements.txt'}
REQUIRED_FILES={'src/core/textmachine_core.asm','src/utilities/font_editor_ee48_fde7.asm','documentation/ARCHITECTURE.md','documentation/BUILD-AND-MEDIA.md','documentation/MEMORY-MAP.md','documentation/SOURCE-TREE.md','documentation/ORIGINAL-MEDIA.md','documentation/PRINTER-AND-COMMUNICATIONS.md','extracted/expected-hashes.json','original/SHA256SUMS'}
ANON=re.compile(r'(?im)^\s*(?:app|fw|tmbt01[du]|tmgc01[du])_[0-9a-f]{4}\s*:')
INCBIN=re.compile(r'(?i)\b(?:incbin|\.incbin)\b')
LINE_ADDR=re.compile(r'\$[0-9A-Fa-f]{4}\b')

def sha(path:Path)->str:return hashlib.sha256(path.read_bytes()).hexdigest()
def main()->None:
    ap=argparse.ArgumentParser(); ap.add_argument('--json',type=Path); args=ap.parse_args()
    failures=[]; top={p.name for p in ROOT.iterdir() if p.name not in {'.git','build','__pycache__'}}
    missing_top=sorted(REQUIRED_TOP-top)
    forbidden_top=sorted(top & {'docs','reference','patches','RELEASE_NOTES.md','build.py','.github'})
    if missing_top: failures.append('missing ScreenMachine-pattern top-level entries')
    if forbidden_top: failures.append('legacy repository layout remains')
    missing_files=sorted(name for name in REQUIRED_FILES if not (ROOT/name).is_file())
    if missing_files: failures.append('required publication files missing')
    source_findings={'anonymous_labels':[],'incbin':[],'address_trailing_comments':[]}
    for path in sorted((ROOT/'src').rglob('*.asm')):
        text=path.read_text(encoding='utf-8')
        rel=path.relative_to(ROOT).as_posix()
        if ANON.search(text): source_findings['anonymous_labels'].append(rel)
        if INCBIN.search(text): source_findings['incbin'].append(rel)
        for line in text.splitlines():
            if ';' not in line: continue
            code,comment=line.split(';',1)
            if code.strip() and LINE_ADDR.search(comment):
                source_findings['address_trailing_comments'].append(rel); break
    if source_findings['anonymous_labels']: failures.append('generated address labels remain')
    if source_findings['incbin']: failures.append('binary includes remain in assembly')
    if source_findings['address_trailing_comments']: failures.append('numeric addresses remain in line-end comments')
    versioned_docs=sorted(p.name for p in (ROOT/'documentation').iterdir() if p.is_file() and re.search(r'(?:^|[_-])v?\d{3}(?:\.|[_-])',p.name,re.I))
    if versioned_docs: failures.append('iteration documents leaked into publication documentation')
    hashes=json.loads((ROOT/'extracted/expected-hashes.json').read_text(encoding='utf-8'))
    if len(hashes.get('historical_binaries',{}))!=14: failures.append('historical hash set is not complete')
    for name,expected in hashes.get('original_media',{}).items():
        path=ROOT/'original'/name
        if not path.is_file() or sha(path)!=expected: failures.append(f'original fingerprint mismatch: {name}')
    trailing=[]
    for path in ROOT.rglob('*'):
        if not path.is_file() or 'build' in path.parts or '__pycache__' in path.parts: continue
        if path.suffix.lower() not in {'.md','.py','.asm','.json','.csv','.txt','.sh','.ps1',''}: continue
        try: lines=path.read_text(encoding='utf-8').splitlines()
        except UnicodeDecodeError: continue
        if any(line.rstrip()!=line for line in lines): trailing.append(path.relative_to(ROOT).as_posix())
    if trailing: failures.append('trailing whitespace present')
    report={'schema':1,'passed':not failures,'failures':failures,'missing_top_level':missing_top,'forbidden_legacy_top_level':forbidden_top,'missing_files':missing_files,'versioned_documentation':versioned_docs,'source_findings':source_findings,'files_with_trailing_whitespace':trailing}
    text=json.dumps(report,indent=2)+'\n'; print(text,end='')
    if args.json:
        out=args.json if args.json.is_absolute() else ROOT/args.json
        out.parent.mkdir(parents=True,exist_ok=True); out.write_text(text,encoding='utf-8')
    if failures: raise SystemExit(1)
if __name__=='__main__': main()
