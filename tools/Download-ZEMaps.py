"""Download the configured ZE catalog with SteamCMD and stage complete VPK packages in the CS2 Steam library."""
from pathlib import Path
import argparse,json,struct,subprocess,shutil,time,hashlib

def inspect(directory):
 roots=sorted(directory.glob('*_dir.vpk')) or sorted(p for p in directory.glob('*.vpk') if not p.stem[-4:-3]=='_')
 maps=[]
 for p in roots:
  with p.open('rb') as f:
   h=f.read(12)
   if len(h)!=12:raise ValueError('Truncated VPK: '+p.name)
   magic,version,size=struct.unpack('<III',h)
   if magic!=0x55aa1234 or version not in (1,2):raise ValueError('Invalid VPK: '+p.name)
   start=28 if version==2 else 12;f.seek(start);data=f.read(size)
  if len(data)!=size:raise ValueError('Truncated VPK directory')
  i=0
  def text():
   nonlocal i
   end=data.index(b'\0',i);v=data[i:end].decode();i=end+1;return v
  while True:
   ext=text()
   if not ext:break
   while True:
    folder=text()
    if not folder:break
    while True:
     name=text()
     if not name:break
     crc,pre,archive,off,length,term=struct.unpack_from('<IHHIIH',data,i);i+=18+pre
     if term!=0xffff:raise ValueError('Invalid VPK entry terminator')
     source=p if archive==0x7fff else p.with_name(p.name.removesuffix('_dir.vpk')+f'_{archive:03d}.vpk')
     required=off+length+(start+size if archive==0x7fff else 0)
     if not source.exists() or source.stat().st_size<required:raise ValueError('Missing/truncated VPK segment: '+source.name)
     if folder=='maps' and ext in ('vpk','vmap_c') and name.lower().startswith('ze_') and not name.lower().endswith('_skybox'):maps.append({'name':name.lower(),'archive':p.name})
 if not maps:raise ValueError('No ZE map in package')
 return maps

def main():
 parser=argparse.ArgumentParser(description=__doc__)
 parser.add_argument('--steamcmd',type=Path,required=True)
 parser.add_argument('--cache',type=Path,required=True)
 parser.add_argument('--workshop-root',type=Path,default=Path(r'C:/Program Files (x86)/Steam/steamapps/workshop/content/730'))
 parser.add_argument('--catalog',type=Path,default=Path(__file__).resolve().parents[1]/'maps/ze-catalog.json')
 args=parser.parse_args();root=Path(__file__).resolve().parents[1];catalog=json.loads(args.catalog.read_text());destroot=args.workshop_root.resolve();cache=args.cache.resolve();destroot.mkdir(parents=True,exist_ok=True);cache.mkdir(parents=True,exist_ok=True)
 report={'workshop_root':str(destroot),'results':[]};logs=root/'download-logs';logs.mkdir(exist_ok=True)
 for index,item in enumerate(catalog['maps'],1):
  wid=item['workshop_id'];assert wid.isdigit();dest=(destroot/wid).resolve();assert dest.parent==destroot
  try:
   try:found=inspect(dest);status='already-installed'
   except (ValueError,OSError):
    source=(cache/'steamapps/workshop/content/730'/wid).resolve();assert source.is_relative_to(cache)
    try:found=inspect(source)
    except (ValueError,OSError):
     command=[str(args.steamcmd.resolve()),'+force_install_dir',str(cache),'+login','anonymous','+workshop_download_item','730',wid,'validate','+quit']
     run=subprocess.run(command,capture_output=True,text=True,errors='replace',timeout=1200)
     log=run.stdout+'\n'+run.stderr;(logs/(wid+'.log')).write_text(log)
     if 'Success. Downloaded item '+wid not in log:raise RuntimeError('SteamCMD did not confirm download; see '+str(logs/(wid+'.log')))
     found=inspect(source)
    dest.mkdir(exist_ok=True)
    for p in source.glob('*.vpk'):
     target=(dest/p.name).resolve();assert target.parent==dest
     # Source/destination are verified beneath the explicit cache/Steam roots.
     shutil.copy2(p,target)
    found=inspect(dest);status='downloaded'
   expected=[m for m in found if m['name']==item['name']];chosen=(expected or found)[0]
   config={'name':chosen['name'],'workshop_id':wid,'archive':chosen['archive'],'map_pattern':chosen['name']+'*','walkable_seeds':[],'configured_name':item['configured_name'],'source_url':item['source_url'],'notes':'Default spawn seeding is a starting point. Verify all teleport-separated stages and ladder coverage.'}
   configPath=root/'maps'/(chosen['name']+'.json')
   if chosen['name']=='ze_naruto_z':configPath=root/'maps/naruto.json'
   if not configPath.exists():configPath.write_text(json.dumps(config,indent=2)+'\n')
   files=[{'name':p.name,'bytes':p.stat().st_size,'sha256':hashlib.sha256(p.read_bytes()).hexdigest()} for p in sorted(dest.glob('*.vpk'))]
   entry={'id':wid,'name':chosen['name'],'status':status,'directory':str(dest),'config':str(configPath.relative_to(root)),'files':files}
   print(f'[{index}/{len(catalog["maps"])}] {status}: {chosen["name"]} ({sum(f["bytes"] for f in files)/2**20:.1f} MiB)',flush=True)
  except Exception as e:
   entry={'id':wid,'name':item['name'],'status':'failed','error':str(e)};print('FAILED '+item['name']+': '+str(e),flush=True)
  report['results'].append(entry);(root/'maps/download-report.json').write_text(json.dumps(report,indent=2)+'\n')
 failures=[r for r in report['results'] if r['status']=='failed'];print('Completed:',len(report['results'])-len(failures),'Failed:',len(failures),flush=True)
 if failures:raise SystemExit(1)
if __name__=='__main__':main()
