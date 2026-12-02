'use strict';
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

class Element {
  constructor(tag, doc) {
    this.tagName = tag.toUpperCase(); this.ownerDocument = doc; this.children = []; this.parentNode = null;
    this.style = {setProperty(key,value){this[key]=String(value)},getPropertyValue(key){return this[key]||''},removeProperty(key){const v=this[key];delete this[key];return v}};
    this.dataset = {}; this.attributes = {}; this.listeners = new Map();
    this.className = ''; this._text = ''; this.value = ''; this.disabled = false; this.hidden = false;
    this.classList = {
      add: (...names) => { this.className = [...new Set([...this.className.split(/\s+/).filter(Boolean), ...names])].join(' '); },
      remove: (...names) => { this.className = this.className.split(/\s+/).filter(n => !names.includes(n)).join(' '); },
      contains: name => this.className.split(/\s+/).includes(name),
      toggle: (name, force) => { const use = force ?? !this.classList.contains(name); this.classList[use ? 'add' : 'remove'](name); return use; }
    };
    if (tag === 'canvas') {
      const noop = () => {};
      const gradient = { addColorStop: noop };
      this.context = new Proxy({ measureText: text => ({ width: String(text).length * 8 }), createLinearGradient: () => gradient, createRadialGradient: () => gradient, canvas: this }, {get(target, key) { return key in target ? target[key] : noop; }});
    }
  }
  get textContent() { return this._text + this.children.map(x => x.textContent).join(''); }
  set textContent(value) { this.replaceChildren(); this._text = String(value); }
  get innerText() { return this.textContent; } set innerText(value) { this.textContent = value; }
  get firstChild() { return this.children[0] || null; } get lastChild() { return this.children.at(-1) || null; }
  get childNodes() { return this.children; }
  append(...nodes) { for (let node of nodes) { if (typeof node === 'string') { const e = new Element('span', this.ownerDocument); e._text = node; node = e; } node.remove(); node.parentNode = this; this.children.push(node); } }
  appendChild(node) { this.append(node); return node; }
  prepend(...nodes) { for (const node of [...nodes].reverse()) { node.remove(); node.parentNode = this; this.children.unshift(node); } }
  replaceChildren(...nodes) { this.children.forEach(x => { x.parentNode = null; }); this.children = []; this._text = ''; this.append(...nodes); }
  remove() { if (this.parentNode) { this.parentNode.children = this.parentNode.children.filter(x => x !== this); this.parentNode = null; } }
  setAttribute(key, value) {
    this.attributes[key] = String(value);
    if (key === 'class') this.className = String(value);
    if (key === 'id') this.id = String(value);
    if (key.startsWith('data-')) this.dataset[key.slice(5).replace(/-([a-z])/g, (_, c) => c.toUpperCase())] = String(value);
  }
  getAttribute(key) { return key === 'class' ? this.className : this.attributes[key] ?? null; }
  removeAttribute(key) { delete this.attributes[key]; }
  addEventListener(type, fn) { if (!this.listeners.has(type)) this.listeners.set(type, new Set()); this.listeners.get(type).add(fn); }
  removeEventListener(type, fn) { this.listeners.get(type)?.delete(fn); }
  dispatchEvent(event) {
    event.target ??= this; event.currentTarget = this; event.preventDefault ??= () => {}; event.stopPropagation ??= () => {};
    for (const fn of [...(this.listeners.get(event.type) || [])]) fn(event);
    if (typeof this[`on${event.type}`] === 'function') this[`on${event.type}`](event);
    return true;
  }
  click() { if (!this.disabled) this.dispatchEvent({type: 'click'}); }
  focus() { this.ownerDocument.activeElement = this; }
  blur() { if (this.ownerDocument.activeElement === this) this.ownerDocument.activeElement = null; }
  getBoundingClientRect() { return {left: 0, top: 0, right: this.width || 720, bottom: this.height || 400, width: this.width || 720, height: this.height || 400}; }
  setPointerCapture() {} releasePointerCapture() {}
  getContext() { return this.context; }
  matches(selector) {
    selector = selector.trim();
    if (selector === '*') return true;
    const not = selector.match(/:not\(([^)]+)\)/);
    if (not && this.matches(not[1])) return false;
    selector = selector.replace(/:not\([^)]+\)/g, '');
    if (selector.includes(':disabled') && !this.disabled) return false;
    if (selector.includes(':enabled') && this.disabled) return false;
    selector = selector.replace(/:(disabled|enabled)/g, '');
    const attrs = [...selector.matchAll(/\[([^\]=]+)(?:=["']?([^"'\]]*)["']?)?\]/g)];
    for (const [, key, value] of attrs) {
      const actual = key.startsWith('data-') ? this.dataset[key.slice(5).replace(/-([a-z])/g, (_, c) => c.toUpperCase())] : this.getAttribute(key);
      if (actual == null || (value !== undefined && String(actual) !== value)) return false;
    }
    selector = selector.replace(/\[[^\]]+\]/g, '');
    const tag = selector.match(/^[a-z][a-z0-9-]*/i)?.[0];
    if (tag && this.tagName.toLowerCase() !== tag.toLowerCase()) return false;
    const id = selector.match(/#([\w-]+)/)?.[1]; if (id && this.id !== id) return false;
    for (const [, name] of selector.matchAll(/\.([\w-]+)/g)) if (!this.classList.contains(name)) return false;
    return true;
  }
  querySelectorAll(selector) {
    const selectors = selector.split(',').map(x => x.trim()), result = [];
    const visit = el => {
      for (const child of el.children) {
        if (selectors.some(s => {
          const parts = s.split(/\s+/); if (!child.matches(parts.pop())) return false;
          let ancestor = child.parentNode;
          while (parts.length) { const p = parts.pop(); while (ancestor && !ancestor.matches(p)) ancestor = ancestor.parentNode; if (!ancestor) return false; ancestor = ancestor.parentNode; }
          return true;
        })) result.push(child);
        visit(child);
      }
    }; visit(this); return result;
  }
  querySelector(selector) { return this.querySelectorAll(selector)[0] || null; }
  closest(selector) { for (let el = this; el; el = el.parentNode) if (el.matches(selector)) return el; return null; }
}
const document = {createElement(tag) { return new Element(tag, this); }, activeElement: null};
const context = vm.createContext({console, Math, JSON, Set, Map, Array, Object, Number, String, Boolean, document});
const resource = path.join(__dirname, '../../Resources/Arcade');
for (const file of ['runtime.js', 'puzzle.js', 'arcade.js', 'brain.js', 'mystery.js', 'survival.js', 'stealth.js', 'retro-core.js', 'retro-contra.js', 'retro-island.js', 'retro-brawler.js', 'retro-battlecity.js', 'retro-plumber.js']) {
  if (fs.existsSync(path.join(resource, file))) vm.runInContext(fs.readFileSync(path.join(resource, file), 'utf8'), context, {filename: file});
}
function createGame(id, options = {}) {
  const session = context.Arcade.createSession(id, {...options, root: document.createElement('div')});
  const tick = session.tick.bind(session);
  session.tick = seconds => {
    if (!Number.isFinite(seconds) || seconds <= 0) return;
    const steps = Math.ceil(seconds * 60); for (let n = 0; n < steps; n++) tick(seconds / steps);
  };
  session.click = element => { if (typeof element === 'string') element = session.root.querySelector(element); if (!element) throw new Error('Missing click target'); element.click(); };
  return session;
}
function createShell() {
  const docEvents = new Element('document', document);
  const body = document.createElement('body'); document.body = body;
  for (const id of ['instructions','instructions-toggle','score','best','clock','save-status','pause','restart','status','stage','game','overlay','overlay-title','overlay-detail','continue','view-result','cancel-restart','leave']) {
    const el=document.createElement(['instructions-toggle','pause','restart','continue','view-result','cancel-restart','leave'].includes(id)?'button':'div'); el.id=id;
    if(id==='overlay')el.hidden=true;
    body.append(el);
  }
  document.getElementById = id => body.querySelector('#'+id);
  document.addEventListener = docEvents.addEventListener.bind(docEvents);
  document.removeEventListener = docEvents.removeEventListener.bind(docEvents);
  const events=new Element('window',document), messages=[]; let now=0, nextFrame;
  context.window=context; context.performance={now:()=>now};
  context.addEventListener=events.addEventListener.bind(events);
  context.webkit={messageHandlers:{arcade:{postMessage:value=>messages.push(value)}}};
  context.requestAnimationFrame=fn=>{nextFrame=fn;};
  vm.runInContext(fs.readFileSync(path.join(resource,'shell.js'),'utf8'),context,{filename:'shell.js'});
  return {shell:context.ArcadeShell, document, messages,
    frame(seconds=1/60){ now+=seconds*1000; const fn=nextFrame;nextFrame=null;fn(now); },
    dispatch(event){events.dispatchEvent(event);}
  };
}
module.exports = {createGame, Arcade: context.Arcade, Element, document, createShell};
