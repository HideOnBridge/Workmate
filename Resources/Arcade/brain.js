(function () {
'use strict';
const COLORS=['红色','蓝色','绿色','紫色','橙色','青色'];
const INKS=['#e34d59','#3973dc','#258846','#9760d1','#dd7b1e','#16959c'];
const WORDS=['planet','garden','window','coffee','forest','bridge','orange','silver','puzzle','travel','cloud','piano','happy','ocean','light','mouse','flower','sunrise','blanket','rainbow'];
const SUITS=['♠','♥','♣','♦'];
const rank=c=>c%13+1;
const label=c=>SUITS[Math.floor(c/13)]+({1:'A',11:'J',12:'Q',13:'K'}[rank(c)]||rank(c));
const deck=()=>Array.from({length:52},(_,i)=>i);
const golfLegal=(a,b)=>Math.abs(rank(a)-rank(b))===1;
function evaluate24(expression,numbers){
 const text=String(expression).replace(/×/g,'*').replace(/÷/g,'/').replace(/\s/g,'');
 if(!text||text.length>120||/[^0-9+*/()\-]/.test(text))throw Error('请只使用题目数字、四则运算和括号');
 const tokens=text.match(/\d+|[+*/()\-]/g)||[];
 const used=tokens.filter(t=>/^\d+$/.test(t)).map(Number).sort((a,b)=>a-b),expected=[...numbers].sort((a,b)=>a-b);
 if(used.length!==4||used.some((n,i)=>n!==expected[i]))throw Error('四个题目数字都必须使用一次');
 let p=0;
 function primary(){const t=tokens[p++];if(t==='('){const v=sum();if(tokens[p++]!==')')throw Error('括号不匹配');return v;}if(!t||!/^\d+$/.test(t))throw Error('算式格式不正确');return Number(t);}
 function product(){let v=primary();while(tokens[p]==='*'||tokens[p]==='/'){const op=tokens[p++],r=primary();if(op==='/'&&Math.abs(r)<1e-10)throw Error('不能除以零');v=op==='*'?v*r:v/r;}return v;}
 function sum(){let v=product();while(tokens[p]==='+'||tokens[p]==='-'){const op=tokens[p++],r=product();v=op==='+'?v+r:v-r;}return v;}
 const result=sum();if(p!==tokens.length||!Number.isFinite(result))throw Error('算式格式不正确');return result;
}
function solve24(numbers){
 function visit(items){
  if(items.length===1)return Math.abs(items[0].v-24)<1e-8?items[0].t:null;
  for(let i=0;i<items.length;i++)for(let j=i+1;j<items.length;j++){
   const a=items[i],b=items[j],rest=items.filter((_,k)=>k!==i&&k!==j);
   const candidates=[[a.v+b.v,'('+a.t+'+'+b.t+')'],[a.v-b.v,'('+a.t+'-'+b.t+')'],[b.v-a.v,'('+b.t+'-'+a.t+')'],[a.v*b.v,'('+a.t+'*'+b.t+')']];
   if(Math.abs(b.v)>1e-10)candidates.push([a.v/b.v,'('+a.t+'/'+b.t+')']);
   if(Math.abs(a.v)>1e-10)candidates.push([b.v/a.v,'('+b.t+'/'+a.t+')']);
   for(const [v,t]of candidates){const found=visit([...rest,{v,t}]);if(found)return found;}
  }return null;
 }return visit(numbers.map(v=>({v,t:String(v)})));
}
function feedback(secret,guess){let exact=0;const a=Array(6).fill(0),b=Array(6).fill(0);secret.forEach((c,i)=>{if(c===guess[i])exact++;else{a[c]++;b[guess[i]]++;}});return {exact,misplaced:a.reduce((s,c,i)=>s+Math.min(c,b[i]),0)};}
function children(index){let row=0;while((row+1)*(row+2)/2<=index)row++;if(row===6)return [];const col=index-row*(row+1)/2,start=(row+1)*(row+2)/2;return [start+col,start+col+1];}
const exposed=(i,removed)=>!removed[i]&&children(i).every(c=>removed[c]);
Arcade.rules=Arcade.rules||{};
Arcade.rules.brain={evaluate24,solve24,mastermindFeedback:feedback,rank,cardLabel:label,golfLegal,pyramidChildren:children,pyramidExposed:exposed};
function setup(api,note){const box=api.el('div','game-stack brain-game'),stage=api.el('div','brain-stage'),message=api.el('p','game-note brain-feedback');message.setAttribute('aria-live','polite');box.append(api.el('p','game-note',note),stage,message);api.root.append(box);return {stage,say:t=>{message.textContent=t;}};}
function button(api,text,fn,id,cls){const b=api.button(text,fn,cls||'choice');if(id)b.dataset.action=id;return b;}
function input(api,placeholder,change,submit){const x=api.el('input','brain-input');x.type='text';x.autocomplete='off';x.spellcheck=false;x.placeholder=placeholder;x.setAttribute('aria-label',placeholder);api.on(x,'input',()=>change(x.value));api.on(x,'keydown',e=>{if(e.key==='Enter'){e.preventDefault();submit();}});return x;}
function clock(api,seconds,tick,end){let n=seconds;api.every(1,()=>{n--;tick(n);if(n<=0)end();});}

Arcade.register('memory',api=>{
 const ui=setup(api,'翻开两张卡片，找齐八对相同图案。不同图案会稍后盖回。');
 const icons=['🌻','🍉','🍒','🐢','🐳','🍄','🚲','⭐'],cards=api.shuffle([...icons,...icons]),matched=Array(16).fill(false);
 let open=[],moves=0,busy=false,pairs=0;
 function render(){const grid=api.el('div','game-grid brain-memory');cards.forEach((c,i)=>{const shown=matched[i]||open.includes(i),b=button(api,shown?c:'?',()=>choose(i),'card-'+i,'tile '+(matched[i]?'good':shown?'selected':''));b.disabled=matched[i];b.setAttribute('aria-label','第 '+(i+1)+' 张卡片'+(shown?'：'+c:'，未翻开'));grid.append(b);});ui.stage.replaceChildren(grid);api.status('配对 '+pairs+'/8 · 翻牌 '+moves+' 次');}
 function choose(i){if(busy||matched[i]||open.includes(i))return;open.push(i);render();if(open.length!==2)return;moves++;if(cards[open[0]]===cards[open[1]]){open.forEach(n=>{matched[n]=true;});open=[];pairs++;api.score(Math.max(0,pairs*100-Math.max(0,moves-pairs)*4));render();if(pairs===8)api.end('全部配对成功！共翻牌 '+moves+' 次。');}else{busy=true;render();api.after(.7,()=>{open=[];busy=false;render();});}}
 render();return {getState:()=>({cards:[...cards],matched:[...matched],open:[...open],moves,pairs,busy})};
});
Arcade.register('simon',api=>{
 const ui=setup(api,'记住闪亮色块的顺序，再按相同顺序点击。数字键 1–4 也可操作，完成十轮获胜。'),sequence=[];
 let phase='showing',position=0,lit=-1,round=0;
 function render(){const grid=api.el('div','game-grid brain-simon');COLORS.slice(0,4).forEach((c,i)=>{const b=button(api,(i+1)+' · '+c,()=>choose(i),'color-'+i,'tile brain-color '+(lit===i?'selected':''));b.style.setProperty('--brain-color',INKS[i]);b.disabled=phase!=='input';grid.append(b);});ui.stage.replaceChildren(grid);api.status('第 '+round+'/10 轮 · '+(phase==='input'?'轮到你了 '+position+'/'+sequence.length:'请观察顺序'));}
 function next(){phase='showing';position=0;round++;sequence.push(api.int(0,3));render();sequence.forEach((c,i)=>{api.after(.35+i*.75,()=>{lit=c;render();});api.after(.85+i*.75,()=>{lit=-1;render();});});api.after(.35+sequence.length*.75,()=>{phase='input';render();});}
 function choose(c){if(phase!=='input')return;if(sequence[position]!==c){phase='lost';api.end('顺序记错了，完成了 '+(round-1)+' 轮。',(round-1)*100);return;}position++;lit=c;render();api.after(.15,()=>{lit=-1;render();});if(position===sequence.length){api.score(round*100);if(round===10){phase='won';api.end('十轮全部完成！');}else{phase='showing';render();api.after(.65,next);}}}
 api.onKey((k,down)=>{if(down&&/^[1-4]$/.test(k))choose(Number(k)-1);});next();return {getState:()=>({sequence:[...sequence],phase,position,lit,round})};
});
Arcade.register('whackamole',api=>{
 const ui=setup(api,'点击冒出来的地鼠。打中加十分，点空扣三分。三十秒后结算。');let mole=api.int(0,8),hits=0,misses=0,points=0,remaining=30;
 function render(){const grid=api.el('div','game-grid brain-moles');for(let i=0;i<9;i++){const b=button(api,i===mole?'🐹':'🕳️',()=>{if(i===mole){hits++;points+=10;mole=-1;}else{misses++;points=Math.max(0,points-3);}api.score(points);render();},'hole-'+i,'tile');b.setAttribute('aria-label','第 '+(i+1)+' 个洞'+(i===mole?'，有地鼠':'，空'));grid.append(b);}ui.stage.replaceChildren(grid);api.status(remaining+' 秒 · 命中 '+hits+' · 得分 '+points);}
 api.every(.75,()=>{mole=api.int(0,8);render();});clock(api,30,n=>{remaining=n;render();},()=>api.end('时间到！命中 '+hits+' 次，点空 '+misses+' 次。',points));render();return {getState:()=>({mole,hits,misses,points,remaining})};
});
Arcade.register('reaction',api=>{
 const ui=setup(api,'等待按钮变绿后立刻点击，或按空格。提前操作会判为抢跑。');let phase='waiting',elapsed=0,signalAt=0,milliseconds=null;const delay=1.5+api.random()*3;
 const b=button(api,'等待绿色信号…',press,'react','brain-reaction tile');ui.stage.append(b);api.loop((dt,t)=>{elapsed=t;});api.after(delay,()=>{phase='ready';signalAt=elapsed;b.textContent='现在点击！';b.classList.add('good');api.status('绿色信号已出现');});
 function press(){if(phase==='waiting'){phase='false-start';api.end('抢跑了！下次请等到绿色信号出现。',0);}else if(phase==='ready'){milliseconds=Math.max(0,Math.round((elapsed-signalAt)*1000));phase='done';api.end('反应时间 '+milliseconds+' 毫秒。',Math.max(0,1000-milliseconds));}}
 api.onKey((k,d,e)=>{if(d&&k===' '){e.preventDefault();press();}});api.status('等待信号，别抢跑');return {getState:()=>({phase,elapsed,signalAt,milliseconds,delay})};
});
Arcade.register('stroop',api=>{
 const ui=setup(api,'选择文字的「字体颜色」，不要选文字含义。六十秒内答对十五题获胜，答错三次结束。');let ink=0,word=0,correct=0,mistakes=0,remaining=60;
 function render(){const p=api.el('div','brain-stroop big-number',COLORS[word]);p.style.color=INKS[ink];p.setAttribute('aria-label','请辨认字体颜色，文字为'+COLORS[word]);const row=api.el('div','game-row');COLORS.forEach((c,i)=>row.append(button(api,c,()=>choose(i),'answer-'+i)));ui.stage.replaceChildren(p,row);api.status(remaining+' 秒 · 正确 '+correct+'/15 · 错误 '+mistakes+'/3');}
 function next(){ink=api.int(0,5);word=api.int(0,5);render();}
 function choose(c){if(c===ink){correct++;api.score(correct*20);ui.say('答对了！');}else{mistakes++;ui.say('字体实际是'+COLORS[ink]+'。');}if(correct>=15){api.end('十五题挑战完成！',correct*20);return;}if(mistakes>=3){api.end('三次答错，答对了 '+correct+' 题。',correct*20);return;}next();}
 clock(api,60,n=>{remaining=n;render();},()=>api.end('时间到，答对 '+correct+' 题。',correct*20));next();return {getState:()=>({ink,word,correct,mistakes,remaining})};
});
Arcade.register('twentyfour',api=>{
 const ui=setup(api,'每个数字恰好用一次，用 + − × ÷ 和括号算出二十四。可以点击数字，也可直接输入。');
 const hands=[[1,2,3,4],[3,3,8,8],[2,4,6,8],[1,5,5,5],[2,3,4,6],[4,4,7,7],[1,3,4,6],[2,5,7,8],[3,4,4,6],[1,2,7,7]],numbers=[...hands[api.int(0,hands.length-1)]];
 let expression='',attempts=0,solved=false;const x=input(api,'输入计算 24 的算式',v=>{expression=v;},submit),digits=api.el('div','game-row'),ops=api.el('div','game-row'),controls=api.el('div','game-row');
 function append(t){expression=x.value+t;x.value=expression;}
 numbers.forEach((n,i)=>digits.append(button(api,String(n),()=>append(String(n)),'number-'+i,'tile')));['+','-','*','/','(',')'].forEach(t=>ops.append(button(api,t,()=>append(t),'op-'+t)));controls.append(button(api,'清空',()=>{x.value='';expression='';},'clear'),button(api,'检查算式',submit,'submit'));ui.stage.append(digits,x,ops,controls);
 function submit(){expression=x.value;attempts++;try{const v=evaluate24(expression,numbers);if(Math.abs(v-24)<1e-8){solved=true;api.end('算对了！四个数字组成了二十四。',Math.max(10,200-(attempts-1)*10));}else ui.say('当前结果为 '+Math.round(v*10000)/10000+'，继续试试。');}catch(e){ui.say(e.message);}api.status('题目 '+numbers.join('、')+' · 已尝试 '+attempts+' 次');}
 api.status('题目 '+numbers.join('、')+' · 目标 24');return {getState:()=>({numbers:[...numbers],expression,attempts,solved})};
});
Arcade.register('arithmetic',api=>{
 const ui=setup(api,'在六十秒内完成二十道心算题。输入整数答案后按回车或点击提交。');let a=0,b=0,operation='+',answer=0,typed='',correct=0,mistakes=0,remaining=60;
 const prompt=api.el('div','big-number'),x=input(api,'输入答案',v=>{typed=v;},submit);x.inputMode='numeric';ui.stage.append(prompt,x,button(api,'提交答案',submit,'submit'));
 function status(){api.status(remaining+' 秒 · 答对 '+correct+'/20 · 答错 '+mistakes);}
 function next(){operation=['+','-','×','÷'][api.int(0,3)];a=api.int(2,19);b=api.int(2,12);if(operation==='+')answer=a+b;if(operation==='-'){if(a<b)[a,b]=[b,a];answer=a-b;}if(operation==='×'){a=api.int(2,12);answer=a*b;}if(operation==='÷'){answer=a;a*=b;}typed='';x.value='';prompt.textContent=a+' '+operation+' '+b+' = ?';status();}
 function submit(){typed=x.value.trim();if(!/^-?\d+$/.test(typed)){ui.say('请输入一个整数答案。');return;}if(Number(typed)===answer){correct++;api.score(correct*10);ui.say('正确！');}else{mistakes++;ui.say('上一题答案是 '+answer+'。');}if(correct===20)api.end('二十道心算题全部完成！',correct*10+remaining);else next();}
 clock(api,60,n=>{remaining=n;status();},()=>api.end('时间到！答对 '+correct+' 题。',correct*10));next();return {getState:()=>({a,b,operation,answer,typed,correct,mistakes,remaining})};
});
Arcade.register('schulte',api=>{
 const ui=setup(api,'从一依次点击到二十五。每点错一次加罚两秒，限时一百二十秒。'),board=api.shuffle(Array.from({length:25},(_,i)=>i+1));let next=1,elapsed=0,mistakes=0,finished=false;
 function status(){api.status('寻找 '+next+' · '+(elapsed+mistakes*2).toFixed(1)+' 秒 · 错误 '+mistakes);}
 function render(){const grid=api.el('div','game-grid brain-schulte');board.forEach((n,i)=>{const b=button(api,String(n),()=>{if(n===next){next++;api.score((next-1)*10);if(next===26){finished=true;api.end('完成！用时 '+(elapsed+mistakes*2).toFixed(1)+' 秒。',Math.max(25,1500-Math.round((elapsed+mistakes*2)*10)));return;}}else{mistakes++;ui.say('请先找到 '+next+'，加罚两秒。');}render();},'cell-'+i,'tile '+(n<next?'good':''));b.disabled=n<next;b.setAttribute('aria-label','数字 '+n);grid.append(b);});ui.stage.replaceChildren(grid);status();}
 api.loop((dt,t)=>{elapsed=t;status();if(!finished&&elapsed+mistakes*2>=120){finished=true;api.end('时间到！找到 '+(next-1)+'/25 个数字。',(next-1)*10);}});render();return {getState:()=>({board:[...board],next,elapsed,mistakes,finished})};
});
Arcade.register('typing',api=>{
 const ui=setup(api,'按提示输入英文单词，按回车确认。六十秒内输入十个单词即可获胜。'),words=api.shuffle(WORDS).slice(0,10);let index=0,typed='',mistakes=0,remaining=60;
 const prompt=api.el('div','big-number brain-word',words[0]),x=input(api,'输入上方英文单词',v=>{typed=v;},submit);ui.stage.append(prompt,x,button(api,'确认单词',submit,'submit'));
 function status(){api.status(remaining+' 秒 · 完成 '+index+'/10 · 错误 '+mistakes);}
 function submit(){typed=x.value.trim().toLowerCase();if(!typed)return;if(typed===words[index]){index++;api.score(index*20);ui.say('输入正确！');if(index===10){api.end('十个单词全部完成！',200+remaining);return;}prompt.textContent=words[index];}else{mistakes++;ui.say('再检查一下字母，继续试试。');}typed='';x.value='';status();}
 clock(api,60,n=>{remaining=n;status();},()=>api.end('时间到，完成 '+index+' 个单词。',index*20));status();return {getState:()=>({words:[...words],index,word:words[index]||'',typed,mistakes,remaining})};
});
Arcade.register('scramble',api=>{
 const ui=setup(api,'把打乱的英文字母还原成单词。可以点击字母或直接输入，解开八个单词获胜。'),words=api.shuffle(WORDS).slice(0,8);let index=0,word='',letters=[],answer='',attempts=0;
 const prompt=api.el('div','big-number brain-word'),x=input(api,'输入还原后的英文单词',v=>{answer=v;},submit),choices=api.el('div','game-row'),controls=api.el('div','game-row');controls.append(button(api,'退格',()=>{answer=x.value.slice(0,-1);x.value=answer;},'backspace'),button(api,'清空',()=>{answer='';x.value='';},'clear'),button(api,'检查单词',submit,'submit'));ui.stage.append(prompt,choices,x,controls);
 function next(){word=words[index];letters=api.shuffle([...word]);if(letters.join('')===word)letters.push(letters.shift());answer='';x.value='';prompt.textContent=letters.join(' ');choices.replaceChildren(...letters.map((c,i)=>button(api,c.toUpperCase(),()=>{answer=x.value+c;x.value=answer;},'letter-'+i)));api.status('还原单词 '+(index+1)+'/8 · 已尝试 '+attempts+' 次');}
 function submit(){answer=x.value.trim().toLowerCase();attempts++;if(answer===word){index++;api.score(index*30);ui.say('拼对了！');if(index===8){api.end('八个乱序单词全部还原！',Math.max(50,300-attempts*4));return;}next();}else{ui.say('提示：首字母是 '+word[0].toUpperCase()+'，共 '+word.length+' 个字母。');api.status('还原单词 '+(index+1)+'/8 · 已尝试 '+attempts+' 次');}}
 next();return {getState:()=>({index,word,letters:[...letters],answer,attempts})};
});
Arcade.register('hangman',api=>{
 const ui=setup(api,'点击屏幕字母猜出隐藏英文单词，最多猜错六次。也可按键盘字母；P 请点屏幕按钮，P / Esc 用于暂停。'),word=WORDS[api.int(0,WORDS.length-1)].toUpperCase(),guessed=[];let mistakes=0,phase='playing';
 function render(){const masked=api.el('div','big-number brain-word',[...word].map(c=>guessed.includes(c)?c:'＿').join(' ')),lives=api.el('p','game-note','剩余机会：'+'♥'.repeat(6-mistakes)+'♡'.repeat(mistakes)),grid=api.el('div','game-grid brain-alphabet');[...'ABCDEFGHIJKLMNOPQRSTUVWXYZ'].forEach(c=>{const b=button(api,c,()=>guess(c),'letter-'+c,'tile');b.disabled=guessed.includes(c);if(guessed.includes(c))b.classList.add(word.includes(c)?'good':'bad');grid.append(b);});ui.stage.replaceChildren(masked,lives,grid);api.status('单词长度 '+word.length+' · 猜错 '+mistakes+'/6');}
 function guess(c){if(phase!=='playing'||guessed.includes(c))return;guessed.push(c);if(!word.includes(c))mistakes++;render();if([...word].every(t=>guessed.includes(t))){phase='won';api.end('猜对了！单词是 '+word+'。',(6-mistakes)*40+50);}else if(mistakes===6){phase='lost';api.end('机会用完，单词是 '+word+'。',0);}}
 api.onKey((k,d)=>{if(d&&/^[a-z]$/i.test(k))guess(k.toUpperCase());});render();return {getState:()=>({word,guessed:[...guessed],mistakes,phase})};
});
Arcade.register('mastermind',api=>{
 const ui=setup(api,'猜四个可重复的颜色密码。先点位置，再选颜色。● 表示颜色和位置都正确，○ 表示仅颜色正确。最多十次。'),secret=Array.from({length:4},()=>api.int(0,5)),guess=[0,0,0,0],history=[];let selected=0,phase='playing';
 function render(){const slots=api.el('div','game-row'),palette=api.el('div','game-row'),records=api.el('div','brain-history');guess.forEach((c,i)=>{const b=button(api,(i+1)+' · '+COLORS[c],()=>{selected=i;render();},'slot-'+i,'choice brain-color '+(selected===i?'selected':''));b.style.setProperty('--brain-color',INKS[c]);slots.append(b);});COLORS.forEach((c,i)=>palette.append(button(api,c,()=>{guess[selected]=i;selected=(selected+1)%4;render();},'color-'+i)));history.forEach((r,i)=>records.append(api.el('p','game-note',(i+1)+'. '+r.colors.map(c=>COLORS[c]).join(' · ')+'　● '+r.exact+'　○ '+r.misplaced)));ui.stage.replaceChildren(slots,palette,button(api,'提交猜测',submit,'submit'),records);api.status('已猜 '+history.length+'/10 次 · 选中第 '+(selected+1)+' 格');}
 function submit(){const result=feedback(secret,guess);history.push({colors:[...guess],...result});render();if(result.exact===4){phase='won';api.end('破解成功！用了 '+history.length+' 次。',(11-history.length)*100);}else if(history.length===10){phase='lost';api.end('密码是：'+secret.map(c=>COLORS[c]).join(' · ')+'。',0);}}
 render();return {getState:()=>({secret:[...secret],guess:[...guess],history:history.map(r=>({...r,colors:[...r.colors]})),selected,phase})};
});
Arcade.register('nim',api=>{
 const ui=setup(api,'你和电脑轮流取走一至三根火柴，取走最后一根获胜。你先手，电脑会采取最佳策略。');let pile=[18,19,21,22,23,25][api.int(0,5)],moves=0,lastAI=0,phase='playing';
 function render(){const count=api.el('div','big-number',pile+' 根'),sticks=api.el('div','brain-sticks','🪵 '.repeat(pile)),choices=api.el('div','game-row');[1,2,3].forEach(n=>{const b=button(api,'取 '+n+' 根',()=>take(n),'take-'+n);b.disabled=pile<n;choices.append(b);});ui.stage.replaceChildren(count,sticks,choices);api.status('第 '+(moves+1)+' 手 · '+(lastAI?'电脑刚取了 '+lastAI+' 根':'轮到你了'));}
 function take(n){if(phase!=='playing'||n<1||n>3||n>pile)return;pile-=n;moves++;if(pile===0){phase='won';render();api.end('你取走了最后一根，获胜！',200);return;}lastAI=pile%4||api.int(1,Math.min(3,pile));pile-=lastAI;render();if(pile===0){phase='lost';api.end('电脑取走了最后一根。再试试寻找四的规律。',0);}}
 render();return {getState:()=>({pile,moves,lastAI,phase})};
});
Arcade.register('rps',api=>{
 const ui=setup(api,'石头胜剪刀、剪刀胜布、布胜石头。先赢三局获胜，平局不计分。'),names=['✊ 石头','✌️ 剪刀','✋ 布'];let wins=0,losses=0,ties=0,player=null,computer=null,phase='playing';
 function play(c){player=c;computer=api.int(0,2);if(player===computer){ties++;ui.say(names[player]+' 对 '+names[computer]+'：平局！');}else if((player+1)%3===computer){wins++;ui.say('你出'+names[player]+'，电脑出'+names[computer]+'：你赢了！');}else{losses++;ui.say('你出'+names[player]+'，电脑出'+names[computer]+'：电脑赢了。');}api.score(wins*50);api.status('你 '+wins+' : '+losses+' 电脑 · 平局 '+ties);if(wins===3){phase='won';api.end('你先赢三局，比赛获胜！',200);}else if(losses===3){phase='lost';api.end('电脑先赢三局，再来一场吧。',wins*50);}}
 const row=api.el('div','game-row');names.forEach((n,i)=>row.append(button(api,n,()=>play(i),'choice-'+i,'tile')));ui.stage.append(row);api.status('你 0 : 0 电脑');return {getState:()=>({wins,losses,ties,player,computer,phase})};
});
Arcade.register('higherlower',api=>{
 const ui=setup(api,'猜下一张牌更高、更低或相同。A 最小、K 最大。连续猜对十次获胜，猜错结束。'),cards=api.shuffle(deck());let current=cards.pop(),streak=0,previous=null,phase='playing';const display=api.el('div','brain-playing-card big-number',label(current)),controls=api.el('div','game-row');[['higher','更高 ↑'],['lower','更低 ↓'],['equal','相同 =']].forEach(([d,t])=>controls.append(button(api,t,()=>choose(d),d)));ui.stage.append(display,controls);
 function choose(d){previous=current;current=cards.pop();display.textContent=label(current);const comparison=rank(current)===rank(previous)?'equal':rank(current)>rank(previous)?'higher':'lower';if(d!==comparison){phase='lost';api.end(label(previous)+' → '+label(current)+'，猜错了。连续猜对 '+streak+' 次。',streak*30);return;}streak++;api.score(streak*30);ui.say(label(previous)+' → '+label(current)+'，猜对了！');api.status('连续猜对 '+streak+'/10 · 剩余 '+cards.length+' 张');if(streak===10){phase='won';api.end('连续猜对十次！',400);}}
 api.status('连续猜对 0/10 · 剩余 '+cards.length+' 张');return {getState:()=>({current,previous,remaining:cards.length,streak,phase})};
});
Arcade.register('golfsolitaire',api=>{
 const ui=setup(api,'只能移走每列最下方的牌，它必须与弃牌堆顶相差一点。A 与 K 不相连。没有可移牌时翻库存，清空七列获胜。'),cards=api.shuffle(deck()),columns=Array.from({length:7},()=>cards.splice(0,5)),stock=[...cards];let waste=stock.pop(),removed=0,phase='playing';
 function check(){api.score(removed*20);if(columns.every(c=>!c.length)){phase='won';api.end('七列牌全部清空！',1000+stock.length*10);}else if(!stock.length&&!columns.some(c=>c.length&&golfLegal(c[c.length-1],waste))){phase='lost';api.end('库存耗尽，没有可接的牌。移走了 '+removed+'/35 张。',removed*20);}}
 function render(){const board=api.el('div','brain-golf-board');columns.forEach((col,c)=>{const stack=api.el('div','brain-card-column');if(!col.length)stack.append(api.el('span','muted','已清空'));col.forEach((card,i)=>{const free=i===col.length-1,b=button(api,label(card),()=>{if(!free)return;if(!golfLegal(card,waste)){ui.say('请选择与弃牌堆顶相差一点的牌，或者翻库存。');return;}waste=col.pop();removed++;render();check();},'card-'+c+'-'+i,'brain-card '+(free&&golfLegal(card,waste)?'selected':''));b.disabled=!free;b.setAttribute('aria-label','第 '+(c+1)+' 列，'+label(card)+(free?'，可操作':'，被覆盖'));stack.append(b);});board.append(stack);});const toolbar=api.el('div','game-row');toolbar.append(api.el('span','stat','弃牌：'+label(waste)));const draw=button(api,'翻库存（'+stock.length+'）',()=>{if(!stock.length)return;waste=stock.pop();ui.say('翻出 '+label(waste)+'。');render();check();},'draw');draw.disabled=!stock.length;toolbar.append(draw);ui.stage.replaceChildren(board,toolbar);api.status('已移走 '+removed+'/35 · 库存 '+stock.length);}
 render();return {getState:()=>({columns:columns.map(c=>[...c]),stock:[...stock],waste,removed,phase})};
});
Arcade.register('pyramidsolitaire',api=>{
 const ui=setup(api,'移走两张相加为十三的露出牌，K 可单独移走。A=1、J=11、Q=12。下方两张都移走后才露出，可与库存顶牌配对。库存只能翻一遍。'),shuffled=api.shuffle(deck()),cards=shuffled.splice(0,28),stock=[...shuffled],waste=[],removed=Array(28).fill(false);let selected=null,phase='playing';
 const value=l=>l.kind==='board'?cards[l.index]:waste[waste.length-1],available=l=>l.kind==='board'?exposed(l.index,removed):waste.length>0;
 function remove(l){if(l.kind==='board')removed[l.index]=true;else waste.pop();}
 function check(){const cleared=removed.filter(Boolean).length;api.score(cleared*25);if(cleared===28){phase='won';api.end('金字塔全部拆除！',1000+stock.length*10);return;}const visible=cards.filter((_,i)=>exposed(i,removed));if(waste.length)visible.push(waste[waste.length-1]);const hasMove=visible.some((c,i)=>rank(c)===13||visible.some((d,j)=>j>i&&rank(c)+rank(d)===13));if(!stock.length&&!hasMove){phase='lost';api.end('没有可用配对，移走了 '+cleared+'/28 张塔牌。',cleared*25);}}
 function choose(l){if(!available(l))return;if(rank(value(l))===13){remove(l);selected=null;ui.say('国王单独移走。');}else if(selected&&selected.kind===l.kind&&selected.index===l.index)selected=null;else if(selected&&available(selected)&&rank(value(selected))+rank(value(l))===13){remove(selected);remove(l);selected=null;ui.say('相加为十三，配对成功！');}else{if(selected)ui.say('两张相加不等于十三，已改选当前牌。');selected=l;}render();check();}
 function render(){const pyramid=api.el('div','brain-pyramid');for(let r=0;r<7;r++){const line=api.el('div','brain-pyramid-row');for(let c=0;c<=r;c++){const i=r*(r+1)/2+c;if(removed[i]){line.append(api.el('span','brain-card brain-card-empty',''));continue;}const free=exposed(i,removed),b=button(api,label(cards[i]),()=>choose({kind:'board',index:i}),'card-'+i,'brain-card '+(selected&&selected.kind==='board'&&selected.index===i?'selected':''));b.disabled=!free;b.setAttribute('aria-label',(r+1)+' 行 '+(c+1)+' 列，'+label(cards[i])+(free?'，已露出':'，被覆盖'));line.append(b);}pyramid.append(line);}const toolbar=api.el('div','game-row'),draw=button(api,'翻库存（'+stock.length+'）',()=>{if(!stock.length)return;waste.push(stock.pop());selected=null;render();check();},'draw');draw.disabled=!stock.length;toolbar.append(draw);const top=button(api,waste.length?'顶牌 '+label(waste[waste.length-1]):'暂无库存顶牌',()=>choose({kind:'waste',index:-1}),'waste','choice '+(selected&&selected.kind==='waste'?'selected':''));top.disabled=!waste.length;toolbar.append(top);ui.stage.replaceChildren(pyramid,toolbar);api.status('已移走 '+removed.filter(Boolean).length+'/28 · 库存 '+stock.length);}
 render();return {getState:()=>({cards:[...cards],removed:[...removed],stock:[...stock],waste:[...waste],selected:selected&&{...selected},phase})};
});
})();
