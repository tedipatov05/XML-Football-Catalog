# Прегенерира HTML страниците: python3 build.py
from lxml import etree
doc=etree.parse("teams.xml",etree.XMLParser(load_dtd=True))
xslt=etree.XSLT(etree.parse("teams.xsl"))
for k,o in [("name","ascending"),("founded","ascending"),("titles","descending"),("capacity","descending"),("points","descending")]:
    r=xslt(doc,sortBy=etree.XSLT.strparam(k),order=etree.XSLT.strparam(o))
    open(f"teams-by-{k}.html","wb").write(bytes(r))
import shutil; shutil.copy("teams-by-name.html","index.html")
