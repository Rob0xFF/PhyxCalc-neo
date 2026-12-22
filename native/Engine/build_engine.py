#!/usr/bin/env python3
"""Build the Qt-free core archive and its parity CLI using Apple clang."""
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import argparse, subprocess, os, sys

parser=argparse.ArgumentParser()
parser.add_argument('output',type=Path)
parser.add_argument('--jobs',type=int,default=4)
args=parser.parse_args()
root=Path(__file__).resolve().parent
out=args.output.resolve();out.mkdir(parents=True,exist_ok=True)
sdk=subprocess.check_output(['xcrun','--show-sdk-path'],text=True).strip()
compiler=subprocess.check_output(['xcrun','--find','clang++'],text=True).strip()
common=[compiler,'-std=c++17','-O2','-DNDEBUG','-fvisibility=hidden','-isysroot',sdk,
        '-mmacosx-version-min=26.0','-I'+str(root),'-I'+os.environ.get('BOOST_INCLUDEPATH','/opt/homebrew/opt/boost/include')]
headers=list(root.rglob('*.h'))+list(root.rglob('*.hpp'))+[root.parents[1]/'phynumeric.h']
newest=max(p.stat().st_mtime for p in headers)
sources=sorted((root/'Core').glob('*.cpp'))+sorted((root/'Compat').glob('*.cpp'))+sorted((root/'Compat').glob('*.mm'))+[root/'PhyxEngine.cpp']
def compile(source):
    obj=out/(source.stem+'.o')
    if obj.exists() and obj.stat().st_mtime>=max(source.stat().st_mtime,newest):return obj
    command=common+(['-fobjc-arc'] if source.suffix=='.mm' else [])+['-c',str(source),'-o',str(obj)]
    result=subprocess.run(command,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True)
    if result.returncode:
        print(result.stdout,file=sys.stderr);raise RuntimeError('Compile failed: '+source.name)
    return obj
with ThreadPoolExecutor(max_workers=args.jobs) as pool:objects=list(pool.map(compile,sources))
archive=out/'libPhyxNativeEngine.a'
subprocess.run(['ar','rcs',str(archive),*[str(p) for p in objects]],check=True)
cli=out/'native_engine_cli'
subprocess.run(common+[str(root/'engine_cli.cpp'),str(archive),'-framework','Foundation','-licucore','-o',str(cli)],check=True)
print(archive);print(cli)
