"""Inspect provider contracts on the network-enabled build runner."""
import json
import urllib.request

def get(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent':'Mozilla/5.0'}), timeout=25) as r:
        return json.load(r)
def notice(name, data):
    message = json.dumps(data, ensure_ascii=False)[:6500].replace('%','%25').replace('\n','%0A')
    print(f'::notice title={name}::{message}')
base='https://site.api.espn.com'
for name,url in [('all',base+'/apis/site/v2/sports/soccer/all/scoreboard?limit=1000'),('roster',base+'/apis/site/v2/sports/soccer/tur.1/teams/432/roster')]:
    try:
        d=get(url)
        if name=='all': notice(name, {'keys':list(d),'leagues':d.get('leagues',[])[:2], 'events':d.get('events',[])[:1]})
        else:
            notice(name, {'keys':list(d),'athletes':d.get('athletes',[])[:1]})
            a=d.get('athletes',[])
            if a:
                p=a[0]; p=p.get('items',[p])[0]; aid=p.get('id')
                for typ in ['overview','stats','bio']:
                    try:
                        info=get(f'https://site.web.api.espn.com/apis/common/v3/sports/soccer/tur.1/athletes/{aid}/{typ}')
                        notice(typ,info)
                    except Exception as e: notice(typ,str(e))
    except Exception as e: notice(name,str(e))
