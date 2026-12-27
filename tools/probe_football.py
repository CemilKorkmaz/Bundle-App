"""Inspect provider contracts on the network-enabled build runner."""
import json
import urllib.request

def get(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent':'FutbolTakip/1.1', 'Accept':'application/json'}), timeout=20) as r:
        return json.load(r)
def notice(name, data):
    message = json.dumps(data, ensure_ascii=False)[:5500].replace('%','%25').replace('\n','%0A')
    print(f'::notice title={name}::{message}')
urls = {
'all': 'https://site.api.espn.com/apis/site/v2/sports/soccer/all/scoreboard?limit=1000',
'tm': 'https://transfermarkt-api.fly.dev/players/search?query=Mauro%20Icardi',
'fotmob': 'https://www.fotmob.com/api/teams?id=8637',
'sofa': 'https://www.sofascore.com/api/v1/team/3061/players',
}
for name,url in urls.items():
    try:
        d=get(url)
        if name=='all':
            e=d.get('events',[{}])[0];c=e.get('competitions',[{}])[0]
            notice(name,{'keys':list(e),'extras':{k:v for k,v in e.items() if k not in ['competitions','links']},'links':e.get('links'),'competition':{k:v for k,v in c.items() if k in ['league','leagueId','groups']}})
        elif name=='fotmob': notice(name,{'keys':list(d),'squad':d.get('squad',[])[:1]})
        else: notice(name,d)
    except Exception as e: notice(name,str(e))
