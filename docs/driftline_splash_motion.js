// Motion reference for the DriftLine splash. Port the numbers to GDScript; do not ship this file.
// Canvas 1080 wide. frame(t) returns one SVG frame at time t (seconds). CAR = splash_car.png.
// D mark in a 1024 box. Centre line: closed D. Car travels up the right side.
const OR='#FF7A1A',INK='#14202E',CR='#F4F1EA',CY='#1FA7D6',LIP='#B9520C';
const DP='M322 240H470C640 240 742 360 742 512S640 784 470 784H322Z';
// drift line: polyline along the centre line, bottom -> bowl -> top left. Samples: [x, y, nx, ny, length so far]
const bz=(a,b,c,d,t)=>{const u=1-t;return u*u*u*a+3*u*u*t*b+3*u*t*t*c+t*t*t*d};
const LN=(()=>{const p=[[430,784]];for(let i=0;i<=30;i++)p.push([bz(470,640,742,742,i/30),bz(784,784,664,512,i/30)]);for(let i=1;i<=30;i++)p.push([bz(742,742,640,470,i/30),bz(512,360,240,240,i/30)]);for(let x=450;x>=-200;x-=25)p.push([x,240]);let l=0;return p.map(([x,y],i)=>{const q=p[Math.max(i-1,0)],r=p[Math.min(i+1,p.length-1)],h=Math.hypot(r[0]-q[0],r[1]-q[1]);if(i)l+=Math.hypot(x-q[0],y-q[1]);return[x,y,(r[1]-q[1])/h,-(r[0]-q[0])/h,l]})})();
const at=l=>{let i=1;while(i<LN.length-1&&LN[i][4]<l)i++;const a=LN[i-1],b=LN[i],k=Math.min(1,Math.max(0,(l-a[4])/(b[4]-a[4])));return a.map((v,j)=>v+(b[j]-v)*k)};
const trk=(o,end=405)=>'M'+[...LN.filter(p=>p[4]<end),at(end)].map(p=>(p[0]+p[2]*o).toFixed(1)+' '+(p[1]+p[3]*o).toFixed(1)).join('L');
const road=(w=150)=>`<path d="${DP}" fill="none" stroke="${LIP}" stroke-width="${w}" stroke-linejoin="round" transform="translate(0 26)"/><path d="${DP}" fill="none" stroke="${INK}" stroke-width="${w}" stroke-linejoin="round"/>`;
const marks=(end=405)=>[-34,34].map(o=>`<path d="${trk(o,end)}" fill="none" stroke="${CR}" stroke-width="26" stroke-linecap="round" stroke-linejoin="round"/>`).join('');
const puff=(x,y,r,o=1)=>`<g opacity="${o}"><circle cx="${x}" cy="${y}" r="${r}" fill="${CR}"/><path d="M${x-r} ${y}A${r} ${r} 0 0 0 ${x+r} ${y}A${r*1.25} ${r*.8} 0 0 1 ${x-r} ${y}" fill="#D9CFC0"/></g>`;
const smoke=puff(700,770,44)+puff(765,735,56)+puff(822,690,40);
const CARW=640,carimg=(src,x=690,y=440,w=CARW)=>`<image href="${src}" x="${x-w/2}" y="${y-w/2}" width="${w}" height="${w}"/>`;
const word=(line2=1)=>{const t=(s,y)=>`<text x="0" y="${y}" font-family="Lilita One" font-size="260" letter-spacing="4"`;const L=[['DRIFT',210],['LINE',430]];return `<g transform="skewX(-8)"><path d="M78 40H650V200H78zM78 200H500V420H78z" fill="${INK}"/>`+[[0,20,LIPC,50],[0,0,INK,50]].map(([dx,dy,c,w])=>L.map(([s,y])=>`<text x="${60+dx}" y="${y+dy}" font-family="Lilita One" font-size="260" letter-spacing="4" fill="${c}" stroke="${c}" stroke-width="${w}" stroke-linejoin="round">${s}</text>`).join('')).join('')+L.map(([s,y],i)=>`<text x="60" y="${y}" font-family="Lilita One" font-size="260" letter-spacing="4" fill="${i?OR:CR}">${s}</text>`).join('')+`</g>`};
const LIPC='#0A111A';
const cl=(v,a=0,b=1)=>Math.min(b,Math.max(a,v)),k=(a,b,t)=>cl((t-a)/(b-a)),io=x=>x*x*(3-2*x),back=x=>1+2.2*(x-1)**3+1.2*(x-1)**2,L=(a,b,t)=>a+(b-a)*t;
const W=1080,H=2160,END=2.6;
// t in seconds -> one splash frame
const frame=(t,still)=>{if(still)t=t<.5?0:t<2.2?1.7:t;
 const z=io(k(.35,.95,t)),s=L(.57,2.35,z),cx=L(560,560,z),ox=L(540-560*.57,-845,z),oy=L(H/2-520*.57,H/2-512*2.35+60,z);
 const ex=k(2.05,2.5,t)**1.7,l0=L(462,372,z)+34*k(.95,2.05,t)*z,l=l0+ex*760,p=at(l),turn=-68*io(k(520,800,l)),X=p[0]-L(52,56,z)*(1-ex),Y=p[1]-L(24,10,z)*(1-ex),cw=L(640,430,z),rot=(still?0:Math.sin(t*9)*2.2*z*(1-ex))+turn;
 let sm='';const shake=still?0:Math.max(0,1-Math.abs(t-1.28)/.12)*9;
 if(z==0)sm=smoke;else for(let i=0;i<8;i++){const a=still?i/8:((t*1.4+i/8)%1),q=at(Math.max(0,l-95-a*150)),r=L(30,34,z)*Math.sin(Math.PI*(.18+a*.82));sm+=puff(q[0]+q[2]*(30+(i%3)*22),q[1]+q[3]*(30+(i%3)*22),r)}
 const w1=back(k(1.0,1.24,t)),fade=k(2.4,2.6,t);
 return `<rect width="${W}" height="${H}" fill="${OR}"/><g transform="translate(${shake} ${-shake})"><g transform="translate(${ox} ${oy}) scale(${s})">${road()}${marks(l-L(57,60,z))}${sm}<g transform="rotate(${rot} ${X} ${Y})">${carimg(CAR,X,Y,cw)}</g></g><g transform="translate(${L(-1100,48,w1)} ${H/2-540}) scale(1.27)" opacity="${k(1,1.02,t)}">${word()}</g></g><rect width="${W}" height="${H}" fill="${INK}" opacity="${fade}"/>`};
