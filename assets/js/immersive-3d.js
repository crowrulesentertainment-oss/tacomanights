/* Tacoma Nights immersive 253 skyline — progressive enhancement.
   Three.js is loaded only on the homepage; the existing hero remains the fallback. */
(async () => {
  const hero = document.querySelector('.hero');
  if (!hero || !('WebGLRenderingContext' in window)) return;
  const reduced = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  const canvas = document.createElement('canvas');
  canvas.className = 'tn-3d-canvas';
  canvas.setAttribute('aria-hidden', 'true');
  hero.prepend(canvas);

  let renderer, scene, camera, frame = 0, running = !reduced;
  try {
    const THREE = await import('https://cdn.jsdelivr.net/npm/three@0.170.0/build/three.module.js');
    renderer = new THREE.WebGLRenderer({ canvas, alpha: true, antialias: !matchMedia('(max-width: 760px)').matches });
    renderer.setPixelRatio(Math.min(devicePixelRatio || 1, 1.6));
    renderer.setSize(hero.clientWidth, hero.clientHeight);
    renderer.outputColorSpace = THREE.SRGBColorSpace;
    scene = new THREE.Scene();
    scene.fog = new THREE.FogExp2(0x09111d, 0.027);
    camera = new THREE.PerspectiveCamera(42, hero.clientWidth / hero.clientHeight, 0.1, 180);
    camera.position.set(0, 13, 34);
    camera.lookAt(0, 4, -5);

    scene.add(new THREE.AmbientLight(0x8ea6c4, 1.25));
    const moon = new THREE.DirectionalLight(0xe8d3b4, 2.0);
    moon.position.set(-12, 22, 12); scene.add(moon);
    const crimson = new THREE.PointLight(0xa92d40, 28, 48);
    crimson.position.set(12, 7, 3); scene.add(crimson);
    const gold = new THREE.PointLight(0xc5a16b, 18, 42);
    gold.position.set(-14, 8, -4); scene.add(gold);

    const ground = new THREE.Mesh(new THREE.PlaneGeometry(180, 120), new THREE.MeshStandardMaterial({ color: 0x101a28, roughness: .92, metalness: .12 }));
    ground.rotation.x = -Math.PI / 2; ground.position.y = -0.08; ground.position.z = -22; scene.add(ground);

    const city = new THREE.Group(); scene.add(city);
    const buildingMat = new THREE.MeshStandardMaterial({ color: 0x26384d, metalness: .48, roughness: .55, emissive: 0x101c2d, emissiveIntensity: .45 });
    const windowMat = new THREE.MeshBasicMaterial({ color: 0xc5a16b, transparent: true, opacity: .7 });
    let seed = 253;
    const rand = () => { seed = (seed * 16807) % 2147483647; return (seed - 1) / 2147483646; };
    for (let i = 0; i < 48; i++) {
      const w = 1.2 + rand() * 2.8, h = 3 + rand() * 16, d = 1.4 + rand() * 3;
      const x = (rand() - .5) * 66, z = -10 - rand() * 32;
      const building = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), buildingMat);
      building.position.set(x, h / 2, z); city.add(building);
      if (i % 2 === 0) {
        const count = Math.max(2, Math.floor(h / 2.5));
        for (let j = 0; j < count; j++) {
          const win = new THREE.Mesh(new THREE.PlaneGeometry(.12, .22), windowMat);
          win.position.set(x + (rand() - .5) * w * .65, .8 + j * 1.35, z + d / 2 + .012);
          city.add(win);
        }
      }
    }

    const points = [];
    for (let i = 0; i < 500; i++) points.push((rand() - .5) * 90, rand() * 28 + 1, -rand() * 65);
    const geo = new THREE.BufferGeometry();
    geo.setAttribute('position', new THREE.Float32BufferAttribute(points, 3));
    const stars = new THREE.Points(geo, new THREE.PointsMaterial({ color: 0xd9c4a1, size: .09, transparent: true, opacity: .65 }));
    scene.add(stars);

    const toggle = document.querySelector('[data-3d-toggle]');
    if (toggle) {
      toggle.hidden = false;
      toggle.addEventListener('click', () => {
        running = !running;
        toggle.setAttribute('aria-pressed', String(running));
        toggle.textContent = running ? 'Pause 3D scene' : 'Resume 3D scene';
        if (running) animate();
      });
      toggle.setAttribute('aria-pressed', String(running));
      toggle.textContent = running ? 'Pause 3D scene' : 'Resume 3D scene';
    }

    let pointerX = 0, pointerY = 0;
    hero.addEventListener('pointermove', e => {
      const r = hero.getBoundingClientRect();
      pointerX = ((e.clientX - r.left) / r.width - .5) * 1.1;
      pointerY = ((e.clientY - r.top) / r.height - .5) * .35;
    }, { passive: true });

    const resize = () => {
      if (!renderer) return;
      const w = hero.clientWidth, h = hero.clientHeight;
      camera.aspect = w / h; camera.updateProjectionMatrix(); renderer.setSize(w, h);
    };
    new ResizeObserver(resize).observe(hero);

    function animate() {
      if (!running || document.hidden) return;
      cancelAnimationFrame(frame);
      frame = requestAnimationFrame(() => {
        city.rotation.y += .00045;
        camera.position.x += (pointerX * 2.4 - camera.position.x) * .018;
        camera.position.y += (13 - pointerY * 2 - camera.position.y) * .018;
        camera.lookAt(pointerX * 1.2, 4, -5);
        stars.rotation.y += .00012;
        renderer.render(scene, camera);
        animate();
      });
    }
    document.addEventListener('visibilitychange', () => { if (!document.hidden && running) animate(); });
    animate();
    if (reduced && toggle) toggle.textContent = 'Start 3D scene';
  } catch (error) {
    canvas.remove();
    console.warn('Tacoma Nights 3D scene unavailable; using the standard hero.', error);
  }
})();
