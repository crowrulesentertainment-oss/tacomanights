(() => {
  const $ = (s, root=document) => root.querySelector(s);
  const header = $('.site-header');
  const menu = $('.menu-toggle');
  const nav = $('.nav-links');
  const progress = $('.topline');
  if (menu && nav) menu.addEventListener('click', () => {
    const open = nav.classList.toggle('open');
    menu.setAttribute('aria-expanded', String(open));
  });
  const closeMenu = () => {
    if (nav) nav.classList.remove('open');
    if (menu) menu.setAttribute('aria-expanded','false');
    document.body.classList.remove('menu-open');
  };
  if (nav) nav.querySelectorAll('a').forEach(a => a.addEventListener('click', closeMenu));
  document.addEventListener('keydown', e => { if (e.key === 'Escape') closeMenu(); });
  if (menu && nav) menu.addEventListener('click', () => document.body.classList.toggle('menu-open', nav.classList.contains('open')));
  const current = location.pathname.split('/').pop() || 'index.html';
  if (nav) nav.querySelectorAll('a').forEach(a => {
    const target = a.getAttribute('href').split('#')[0];
    if (target === current || (current === '' && target === 'index.html')) a.setAttribute('aria-current','page');
  });
  const updateProgress = () => {
    const max = document.documentElement.scrollHeight - innerHeight;
    if (progress) progress.style.width = (max > 0 ? scrollY / max * 100 : 0) + '%';
    if (header) header.classList.toggle('scrolled', scrollY > 20);
  };
  addEventListener('scroll', updateProgress, {passive:true}); updateProgress();
  const items = document.querySelectorAll('.reveal');
  if ('IntersectionObserver' in window) {
    const io = new IntersectionObserver(entries => entries.forEach(e => {
      if (e.isIntersecting) { e.target.classList.add('visible'); io.unobserve(e.target); }
    }), {threshold:.12});
    items.forEach(el => io.observe(el));
  } else items.forEach(el => el.classList.add('visible'));
  // Subtle ambient ember/rain glints. Pauses when the tab is hidden and respects reduced motion.
  const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
  const canvas = $('.ambient-canvas');
  if (canvas && !reduce) {
    const ctx = canvas.getContext('2d');
    let w=0,h=0,raf=0,particles=[];
    const resize=()=>{w=canvas.width=innerWidth*devicePixelRatio;h=canvas.height=innerHeight*devicePixelRatio;canvas.style.width=innerWidth+'px';canvas.style.height=innerHeight+'px';ctx.setTransform(devicePixelRatio,0,0,devicePixelRatio,0,0);particles=Array.from({length:Math.min(48,Math.floor(innerWidth/28))},()=>({x:Math.random()*innerWidth,y:Math.random()*innerHeight,r:.4+Math.random()*1.4,v:.12+Math.random()*.35,a:.12+Math.random()*.3}));};
    const draw=()=>{ctx.clearRect(0,0,innerWidth,innerHeight);particles.forEach(p=>{p.y-=p.v;if(p.y< -4){p.y=innerHeight+4;p.x=Math.random()*innerWidth;}ctx.beginPath();ctx.arc(p.x,p.y,p.r,0,Math.PI*2);ctx.fillStyle='rgba(230,166,176,'+p.a+')';ctx.fill();});raf=requestAnimationFrame(draw);};
    const stop=()=>cancelAnimationFrame(raf), start=()=>{stop();draw();};
    resize();start();addEventListener('resize',resize);document.addEventListener('visibilitychange',()=>document.hidden?stop():start());
  }
  document.querySelectorAll('[data-year]').forEach(el=>el.textContent=new Date().getFullYear());
})();