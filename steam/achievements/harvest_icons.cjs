// Original 32px pixel art for the five post-launch achievements.
// Run with Node 22+ from the repository root.
const fs = require('node:fs');
const { crc32, deflateSync } = require('node:zlib');
const root = 'steam/achievements/icons';
const palette = ['29243e','11111b','a96042','e99748','ffcf58','fff1ae','77e0c1','f38ba8','ae92ed','80bef6','538878'];
const pixels = new Uint8Array(1024);
function rect(x,y,w,h,c) {
  for (let j=y; j<y+h; j++) pixels.fill(c,j*32+x,j*32+x+w);
}
function stamp(x,y,rows) {
  rows.forEach((row,j)=>[...row].forEach((c,i)=>{if(c!=='.') rect(x+i,y+j,1,1,+c);}));
}
function crown(x,y,c) {
  stamp(x,y,['....1....','1..151..1','1511C1151','1CCC5CCC1','.1CCCCC1.','.1555551.','.1111111.'].map(s=>s.replaceAll('C',c)));
}
function crate(x,y) {
  stamp(x,y,['.1111111111.','155555544441','133333333321','111111111111','.1433113321.','.1431451321.','.1431441321.','.1433113321.','.1222222221.','144444433331','111111111111']);
}
function num(n){const b=Buffer.alloc(4);b.writeUInt32BE(n);return b;}
function chunk(type,data){
  const body=Buffer.concat([Buffer.from(type),data]);
  return Buffer.concat([num(data.length),body,num(crc32(body))]);
}
function save(name){
  for(const folder of ['256','unlocked','locked']){
    const size=folder==='256'?256:64;
    const data=Buffer.alloc(size*(1+size*3));
    const header=Buffer.concat([num(size),num(size),Buffer.from([8,2,0,0,0])]);
    for(let y=0;y<size;y++)for(let x=0;x<size;x++){
      const rgb=parseInt(palette[pixels[Math.floor(y*32/size)*32+Math.floor(x*32/size)]],16);
      const gray=Math.round(((rgb>>16)+((rgb>>8)&255)+(rgb&255))*0.17);
      data.writeUIntBE(folder==='locked'?gray*0x010101+0x111125:rgb,y*(1+3*size)+1+3*x,3);
    }
    fs.writeFileSync(root+'/'+folder+'/'+name+'.png',Buffer.concat([
      Buffer.from('89504e470d0a1a0a','hex'),chunk('IHDR',header),chunk('IDAT',deflateSync(data)),chunk('IEND',Buffer.alloc(0))
    ]));
  }
  pixels.fill(0);
}
crate(10,13);
stamp(13,5,['..11..','..14..','.1541.','154441','144331','.1111.']);
save('first_crate');
for(let i=0;i<8;i++){
  const x=13+Math.round(9*Math.sin(i*Math.PI/4)), y=13+Math.round(9*Math.cos(i*Math.PI/4));
  rect(x,y,6,6,1);rect(x+1,y+1,4,4,[7,3,4,6,9,8,7,5][i]);rect(x+1,y+1,2,1,5);
}
rect(12,12,8,8,1);rect(13,13,6,6,4);rect(14,14,2,2,5);
save('eight_petals');
crate(3,17);crate(17,4);
for(const [x,y] of [[6,13],[6,9],[10,7],[23,17],[23,21],[19,23]])rect(x,y,3,2,5);
save('honey_route');
[4,7,6,9].forEach((c,i)=>crown(5+13*(i%2),6+12*Math.floor(i/2),c));
save('four_queens');
crate(4,16);crate(16,16);crown(12,6,4);
save('royal_harvest');
