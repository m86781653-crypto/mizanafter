"""Generate labeled synthetic images only, never real evidence."""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
root=Path(sys.argv[1]); root.mkdir(parents=True,exist_ok=True)
fontpath='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
font=ImageFont.truetype(fontpath,64)
for name,serial,value in [
    ('governed-prod-start','MIZANPRODXX','1000'),
    ('governed-prod-stop','MIZANPRODXX','1125'),
    ('governed-prod-wrong','WRONGSERIAL','1000'),
    ('governed-interruption','SEC6PROD','500'),
    ('governed-subscriber','SEC6SERIAL','100'),
    ('governed-subscriber-next','SEC6SERIAL','200'),
    ('governed-tls-probe','METER-90816','123'),
]:
    image=Image.new('RGB',(1200,720),(224,224,224))
    d=ImageDraw.Draw(image)
    d.text((40,100),'SERIAL: '+serial,font=font,fill=(24,24,24))
    d.text((40,430),'READING: '+value,font=font,fill=(24,24,24))
    image.save(root/(name+'.png'))
