/* Tacoma Nights network 3D elements: metallic raven emblem and virtual studio.
   Progressive enhancement: every scene has a styled HTML/CSS fallback. */
const prefersReduced = matchMedia('(prefers-reduced-motion: reduce)').matches;
const mobile = matchMedia('(max-width: 760px)').matches;

async function loadThree() {
  try { return await import('https://cdn.jsdelivr.net/npm/three@0.170.0/build/three.module.js'); }
  catch (error) { console.warn('Three.js unavailable; using the static Tacoma Nights presentation.', error); return null; }
}
function mountRenderer(THREE, canvas, host) {
  if (!canvas || !host) return null;
  try {
    const renderer = new THREE.WebGLRenderer({ canvas, alpha: true, antialias: !mobile });
    renderer.setPixelRatio(Math.min(devicePixelRatio || 1, 1.5));
    renderer.setSize(host.clientWidth, host.clientHeight);
    renderer.outputColorSpace = THREE.SRGBColorSpace;
    renderer.toneMapping = THREE.ACESFilmicToneMapping;
    renderer.toneMappingExposure = 1.18;
    renderer.shadowMap.enabled = true;
    renderer.shadowMap.type = THREE.PCFSoftShadowMap;
    const observer = new ResizeObserver(() => {
      const w = host.clientWidth, h = host.clientHeight;
      renderer.setSize(w, h);
    });
    observer.observe(host);
    return { renderer, observer };
  } catch (error) {
    console.warn('WebGL renderer unavailable for this scene.', error);
    canvas.hidden = true;
    return null;
  }
}

(async () => {
  const THREE = await loadThree();
  if (!THREE) return;

  // A stylized, original raven silhouette built from 3D geometry.
  const ravenCanvas = document.querySelector('#tn-raven-canvas');
  const ravenHost = ravenCanvas?.parentElement;
  const ravenMount = mountRenderer(THREE, ravenCanvas, ravenHost);
  if (ravenMount) {
    const scene = new THREE.Scene();
    const camera = new THREE.PerspectiveCamera(34, ravenHost.clientWidth / ravenHost.clientHeight, .1, 60);
    camera.position.set(0, .25, 8.5);
    const silver = new THREE.MeshStandardMaterial({ color: 0xc7d0d8, metalness: .88, roughness: .23 });
    const darkSilver = new THREE.MeshStandardMaterial({ color: 0x657483, metalness: .82, roughness: .28 });
    const crimson = new THREE.MeshStandardMaterial({ color: 0x9f2639, metalness: .62, roughness: .3 });
    const black = new THREE.MeshStandardMaterial({ color: 0x101722, metalness: .72, roughness: .26 });
    scene.add(new THREE.HemisphereLight(0xbacde0, 0x111925, 2.0));
    const key = new THREE.DirectionalLight(0xffffff, 3.2); key.position.set(-3, 5, 7); scene.add(key);
    const rim = new THREE.PointLight(0xa82d42, 34, 18); rim.position.set(3, 1, -2); scene.add(rim);
    const warm = new THREE.PointLight(0xc5a16b, 22, 15); warm.position.set(-4, -2, 4); scene.add(warm);

    const bird = new THREE.Group(); scene.add(bird);
    const body = new THREE.Mesh(new THREE.SphereGeometry(1, 40, 28), black);
    body.scale.set(1.35, .56, .48); bird.add(body);
    const chest = new THREE.Mesh(new THREE.SphereGeometry(.66, 32, 24), silver);
    chest.scale.set(.9, .66, .45); chest.position.set(-.22, -.04, .18); bird.add(chest);
    const neck = new THREE.Mesh(new THREE.CylinderGeometry(.25, .42, 1.0, 24), darkSilver);
    neck.position.set(.76, .48, 0); neck.rotation.z = -.55; bird.add(neck);
    const head = new THREE.Mesh(new THREE.SphereGeometry(.48, 32, 24), silver);
    head.position.set(1.03, .88, .02); head.scale.set(1.15, .86, .8); bird.add(head);
    const beak = new THREE.Mesh(new THREE.ConeGeometry(.2, .9, 5), crimson);
    beak.rotation.z = -Math.PI / 2; beak.position.set(1.67, .79, .02); bird.add(beak);
    const eye = new THREE.Mesh(new THREE.SphereGeometry(.065, 16, 12), new THREE.MeshBasicMaterial({ color: 0xc5a16b }));
    eye.position.set(1.15, .98, .39); bird.add(eye);
    const wingShape = new THREE.Shape();
    wingShape.moveTo(0, 0); wingShape.quadraticCurveTo(-.55, .85, -1.5, 1.0);
    wingShape.quadraticCurveTo(-1.12, .38, -2.15, -.06);
    wingShape.quadraticCurveTo(-1.05, .04, -.5, -.35); wingShape.lineTo(0, 0);
    const wingGeo = new THREE.ExtrudeGeometry(wingShape, { depth: .09, bevelEnabled: true, bevelSegments: 2, steps: 1, bevelSize: .04, bevelThickness: .04 });
    const leftWing = new THREE.Group(); leftWing.position.set(-.12, .25, .05);
    const leftMesh = new THREE.Mesh(wingGeo, silver); leftWing.add(leftMesh); bird.add(leftWing);
    const rightWing = new THREE.Group(); rightWing.position.set(-.12, .25, -.05); rightWing.scale.z = -1;
    const rightMesh = new THREE.Mesh(wingGeo, darkSilver); rightWing.add(rightMesh); bird.add(rightWing);
    for (let i = 0; i < 4; i++) {
      const feather = new THREE.Mesh(new THREE.ConeGeometry(.16, 1.25, 5), i % 2 ? darkSilver : silver);
      feather.rotation.z = Math.PI / 2 + (i - 1.5) * .11;
      feather.position.set(-1.12 - i * .13, -.12 - i * .07, .04);
      feather.scale.set(.55, 1, .45); bird.add(feather);
    }
    // Layered flight feathers: individually shaped vanes, subtle shafts and
    // alternating graphite/silver finishes catch the studio rim lights.
    const featherShape = new THREE.Shape();
    featherShape.moveTo(0, 0);
    featherShape.quadraticCurveTo(.13, .38, .035, .9);
    featherShape.quadraticCurveTo(0, 1.08, -.035, .9);
    featherShape.quadraticCurveTo(-.13, .38, 0, 0);
    const featherGeo = new THREE.ExtrudeGeometry(featherShape, { depth: .018, bevelEnabled: true, bevelSegments: 2, steps: 1, bevelSize: .012, bevelThickness: .012 });
    for (let side = 0; side < 2; side++) {
      const wing = side === 0 ? leftWing : rightWing;
      for (let row = 0; row < 3; row++) {
        for (let i = 0; i < 9; i++) {
          const feather = new THREE.Mesh(featherGeo, (i + row) % 3 === 0 ? darkSilver : silver);
          feather.position.set(-.18 - i * .19, -.12 - row * .14 + i * .035, .075 + row * .018);
          feather.rotation.z = -.2 - i * .085;
          feather.scale.set(.72 + i * .035, .78 + i * .035, 1);
          wing.add(feather);
        }
      }
    }
    bird.rotation.y = -.25; bird.rotation.z = -.08; bird.scale.setScalar(.88);
    let t = 0, raf = 0;
    const renderRaven = () => {
      if (document.hidden) return;
      raf = requestAnimationFrame(renderRaven);
      if (!prefersReduced) {
        t += .018;
        leftWing.rotation.z = Math.sin(t) * .28;
        rightWing.rotation.z = -Math.sin(t) * .28;
        bird.position.y = Math.sin(t * .55) * .13;
        bird.rotation.y = -.25 + Math.sin(t * .24) * .12;
      }
      ravenMount.renderer.render(scene, camera);
    };
    renderRaven();
    document.addEventListener('visibilitychange', () => {
      if (document.hidden) cancelAnimationFrame(raf); else renderRaven();
    });
  }

  // Virtual broadcast studio: circular stage, lighting truss and display walls.
  const studioCanvas = document.querySelector('#tn-studio-canvas');
  const studioHost = studioCanvas?.parentElement;
  const studioMount = mountRenderer(THREE, studioCanvas, studioHost);
  if (studioMount) {
    const scene = new THREE.Scene();
    scene.fog = new THREE.Fog(0x0b1420, 18, 48);
    const camera = new THREE.PerspectiveCamera(42, studioHost.clientWidth / studioHost.clientHeight, .1, 100);
    camera.position.set(0, 8.5, 19); camera.lookAt(0, 2.3, 0);
    scene.add(new THREE.AmbientLight(0x8198b5, 1.3));
    const spot1 = new THREE.SpotLight(0xe7d1aa, 100, 35, .52, .5, 1);
    spot1.position.set(-7, 12, 4); spot1.target.position.set(0, 0, 0); scene.add(spot1, spot1.target);
    const spot2 = new THREE.SpotLight(0x9f2639, 90, 30, .62, .6, 1);
    spot2.position.set(7, 10, -2); spot2.target.position.set(0, 1, 0); scene.add(spot2, spot2.target);
    const floorMat = new THREE.MeshStandardMaterial({ color: 0x18283a, metalness: .68, roughness: .36 });
    const floor = new THREE.Mesh(new THREE.CircleGeometry(11, 72), floorMat);
    floor.rotation.x = -Math.PI / 2; floor.position.y = -.12; scene.add(floor);
    const ringMat = new THREE.MeshStandardMaterial({ color: 0xb28a58, metalness: .85, roughness: .22, emissive: 0x3d2510 });
    for (const radius of [4.8, 7.6]) {
      const ring = new THREE.Mesh(new THREE.TorusGeometry(radius, .045, 8, 100), ringMat);
      ring.rotation.x = Math.PI / 2; ring.position.y = -.04; scene.add(ring);
    }
    const stage = new THREE.Mesh(new THREE.CylinderGeometry(4.3, 4.5, .42, 64), new THREE.MeshStandardMaterial({ color: 0x27394c, metalness: .7, roughness: .3 }));
    stage.position.y = .12; scene.add(stage);
    const stageTop = new THREE.Mesh(new THREE.CylinderGeometry(4.0, 4.0, .06, 64), new THREE.MeshStandardMaterial({ color: 0x111d2a, metalness: .48, roughness: .32 }));
    stageTop.position.y = .36; scene.add(stageTop);
    const wallMat = new THREE.MeshStandardMaterial({ color: 0x1b2c40, metalness: .65, roughness: .3, emissive: 0x13253b, emissiveIntensity: .8 });
    for (let i = 0; i < 3; i++) {
      const panel = new THREE.Mesh(new THREE.BoxGeometry(4.4, 3.1, .22), wallMat);
      panel.position.set((i - 1) * 4.55, 3.5, -7.4); scene.add(panel);
      const screen = new THREE.Mesh(new THREE.PlaneGeometry(4.0, 2.7), new THREE.MeshBasicMaterial({ color: i === 1 ? 0x8e293b : 0x24445f }));
      screen.position.set((i - 1) * 4.55, 3.55, -7.26); scene.add(screen);
      const frame = new THREE.Mesh(new THREE.BoxGeometry(4.5, .07, .28), ringMat);
      frame.position.set((i - 1) * 4.55, 5.12, -7.35); scene.add(frame);
    }
    const trussMat = new THREE.MeshStandardMaterial({ color: 0x7d8b99, metalness: .88, roughness: .24 });
    const truss = new THREE.Mesh(new THREE.BoxGeometry(18, .12, .16), trussMat);
    truss.position.set(0, 8.5, -2); scene.add(truss);
    for (let i = 0; i < 7; i++) {
      const lamp = new THREE.Mesh(new THREE.CylinderGeometry(.16, .22, .48, 12), ringMat);
      lamp.position.set(-7.5 + i * 2.5, 8.12, -2); scene.add(lamp);
      const glow = new THREE.PointLight(i % 2 ? 0xc5a16b : 0x9f2639, 12, 9);
      glow.position.set(-7.5 + i * 2.5, 7.8, -1); scene.add(glow);
    }
    // Foreground production desk, confidence monitors and broadcast camera rigs
    // add recognizable, correctly scaled studio hardware to the virtual set.
    const equipmentMetal = new THREE.MeshStandardMaterial({ color: 0x53616d, metalness: .82, roughness: .28 });
    const equipmentBlack = new THREE.MeshStandardMaterial({ color: 0x101820, metalness: .52, roughness: .34 });
    const screenMat = new THREE.MeshStandardMaterial({ color: 0x29485e, emissive: 0x17334a, emissiveIntensity: .85, roughness: .22, metalness: .12 });
    const deskTop = new THREE.Mesh(new THREE.BoxGeometry(7.2, .22, 1.35), equipmentBlack);
    deskTop.position.set(0, 1.15, 4.6); scene.add(deskTop);
    for (const x of [-2.6, 0, 2.6]) {
      const leg = new THREE.Mesh(new THREE.BoxGeometry(.16, 1.05, .16), equipmentMetal);
      leg.position.set(x, .55, 4.6); scene.add(leg);
      const monitor = new THREE.Group();
      const bezel = new THREE.Mesh(new THREE.BoxGeometry(1.75, 1.08, .12), equipmentBlack);
      const display = new THREE.Mesh(new THREE.PlaneGeometry(1.55, .88), screenMat);
      display.position.z = .071; monitor.add(bezel, display);
      const stand = new THREE.Mesh(new THREE.BoxGeometry(.12, .34, .12), equipmentMetal);
      stand.position.y = -.69; monitor.add(stand);
      monitor.position.set(x, 2.05, 4.45); monitor.rotation.x = -.12; scene.add(monitor);
    }
    function addBroadcastCamera(x, z, scale = 1) {
      const rig = new THREE.Group();
      const body = new THREE.Mesh(new THREE.BoxGeometry(.9, .62, .72), equipmentBlack);
      const lens = new THREE.Mesh(new THREE.CylinderGeometry(.22, .28, .62, 24), equipmentMetal);
      lens.rotation.x = Math.PI / 2; lens.position.z = .62;
      const glass = new THREE.Mesh(new THREE.CircleGeometry(.19, 24), new THREE.MeshStandardMaterial({ color: 0x315a70, metalness: .72, roughness: .12, emissive: 0x102c40 }));
      glass.position.z = .94;
      rig.add(body, lens, glass);
      const tripod = new THREE.Group();
      const stem = new THREE.Mesh(new THREE.CylinderGeometry(.055, .075, 1.35, 12), equipmentMetal);
      stem.position.y = -.98; tripod.add(stem);
      for (let i = 0; i < 3; i++) {
        const leg = new THREE.Mesh(new THREE.CylinderGeometry(.035, .055, 1.45, 10), equipmentMetal);
        leg.position.y = -1.72; leg.rotation.z = (i - 1) * .42; leg.rotation.x = (i - 1) * .34; tripod.add(leg);
      }
      rig.add(tripod); rig.position.set(x, 2.2, z); rig.scale.setScalar(scale); rig.rotation.y = x > 0 ? -.35 : .35; scene.add(rig);
    }
    addBroadcastCamera(-7.4, 2.4, 1.08);
    addBroadcastCamera(7.4, 2.4, 1.08);
    const practical = new THREE.PointLight(0xe5c48e, 22, 14);
    practical.position.set(0, 3.2, 5.8); scene.add(practical);

    let angle = 0, raf = 0;
    const renderStudio = () => {
      if (document.hidden) return;
      raf = requestAnimationFrame(renderStudio);
      if (!prefersReduced) { angle += .0015; camera.position.x = Math.sin(angle) * .55; camera.lookAt(0, 2.3, 0); }
      studioMount.renderer.render(scene, camera);
    };
    renderStudio();
    document.addEventListener('visibilitychange', () => {
      if (document.hidden) cancelAnimationFrame(raf); else renderStudio();
    });
  }
})();

// Interactive South Sound story map: clearly illustrative, not a navigation map.
const mapCopy = {
  'Tacoma': 'The heart of Tacoma Nights. Share a story from your neighborhood.',
  'Lakewood': 'Community stories, local culture and voices from Lakewood.',
  'Puyallup': 'People, events and perspectives from the Puyallup area.',
  'Gig Harbor': 'Waterfront life, community stories and local happenings.',
  'University Place': 'Neighborhood voices and stories from University Place.'
};
document.querySelectorAll('.tn-map-pin').forEach(pin => {
  pin.addEventListener('click', () => {
    const place = pin.dataset.place;
    const detail = document.querySelector('#tn-map-detail');
    if (!detail || !mapCopy[place]) return;
    detail.innerHTML = '<strong></strong><span></span>';
    detail.querySelector('strong').textContent = place;
    detail.querySelector('span').textContent = mapCopy[place];
    document.querySelectorAll('.tn-map-pin').forEach(p => p.setAttribute('aria-pressed', String(p === pin)));
  });
});
