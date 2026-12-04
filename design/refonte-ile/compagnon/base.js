/* Socle commun des maquettes « compagnon ». Charger après yumi.js. */
const $ = (id) => document.getElementById(id);
RIMS.cosmos = ['#3FE0FF', '#7B5CFF', '#FF4DD2'];

/* Le monde partagé par tous les écrans (mêmes chiffres partout) */
const WORLD = { niveau: 14, xp: 340, xpMax: 500, serie: 12, pieces: 1240, stade: 'enfant', penchant: 'gourmand', prochainStade: 25 };

/* Accessoires dessinés en code. {G} = le dégradé du contour de ce Yumi.
   top : suit le haut de la tête ; face : suit le visage. */
const STAR_D = 'M0-5 1.3-1.3 5 0 1.3 1.3 0 5-1.3 1.3-5 0-1.3-1.3Z';
const STAGES = {
  bebe:     { nom: 'Bébé', niveau: 1, rim: 'calm', rimW: 2.4,
              top: '<path d="M50 9c-1.5-6 3-10.5 8.5-8.6" fill="none" stroke="{G}" stroke-width="2.6" stroke-linecap="round"/>' },
  enfant:   { nom: 'Enfant', niveau: 10, rim: 'calm' },
  gourmand: { nom: 'Gourmand', niveau: 25, rim: 'warn',
              face: '<ellipse cx="24" cy="58" rx="6" ry="3.2" fill="#F58AD9" opacity=".5"/><ellipse cx="76" cy="58" rx="6" ry="3.2" fill="#F58AD9" opacity=".5"/>' },
  sportif:  { nom: 'Sportif', niveau: 25, rim: 'done',
              face: '<path d="M12 33C26 19 74 19 88 33" fill="none" stroke="#FF5D6C" stroke-width="5" stroke-linecap="round"/><path d="M87 32l9-4M87 33l9 3" stroke="#FF5D6C" stroke-width="2.6" stroke-linecap="round"/>' },
  savant:   { nom: 'Savant', niveau: 25, rim: 'think',
              top: '<path d="M50 8V-2" stroke="{G}" stroke-width="2" stroke-linecap="round"/><path d="' + STAR_D + '" transform="translate(50 -5) scale(1.15)" fill="{G}"/>',
              face: '<g fill="none" stroke="#E8ECF8" stroke-width="1.6" opacity=".85"><circle cx="37" cy="45" r="11.5"/><circle cx="63" cy="45" r="11.5"/><path d="M48.5 44q1.5-1.6 3 0"/></g>' },
  adulte:   { nom: 'Adulte', niveau: 50, rim: 'joy', rimW: 3.4,
              top: '<g fill="{G}"><path d="' + STAR_D + '" transform="translate(37 1) scale(.75)"/><path d="' + STAR_D + '" transform="translate(50 -4) scale(1.1)"/><path d="' + STAR_D + '" transform="translate(63 1) scale(.75)"/></g>' },
  cosmique: { nom: 'Cosmique', niveau: 'rare', rim: 'cosmos', rimW: 3.2,
              top: '<g fill="#fff"><circle cx="24" cy="6" r="1.2"/><circle cx="80" cy="2" r="1.6"/><circle cx="90" cy="18" r="1"/><circle cx="12" cy="20" r="1.4"/></g><path d="' + STAR_D + '" transform="translate(70 -4) scale(.8)" fill="{G}"/>',
              face: '<g fill="#fff" opacity=".55"><circle cx="30" cy="62" r=".9"/><circle cx="58" cy="66" r="1.1"/><circle cx="72" cy="30" r=".8"/><circle cx="44" cy="24" r="1"/></g>' },
};

/* Ajoute des accessoires à un Yumi (chaîne SVG renvoyée par yumi()). */
function dress(svg, { top = '', face = '' } = {}) {
  const id = svg.match(/id="(y\d+)g"/)[1], G = `url(#${id}g)`;
  if (top) svg = svg.replace('<g class="tops">', `<g class="tops"><g class="evo-x">${top.replaceAll('{G}', G)}</g>`);
  if (face) svg = svg.replace('<g class="props">', `<g class="props"><g class="evo-x">${face.replaceAll('{G}', G)}</g>`);
  return svg;
}
/* Yumi à un stade d'évolution. opts : size, mood, rim, rimW, cls, top, face (accessoires en plus). */
function evo(stage, opts = {}) {
  const s = STAGES[stage], { size = 100, mood = 'neutre', cls = '' } = opts;
  const svg = yumi({ size, mood, rim: opts.rim || s.rim, rimW: opts.rimW || s.rimW || 2.6, cls: `evo-${stage} ${cls}` });
  return dress(dress(svg, { top: s.top, face: s.face }), { top: opts.top, face: opts.face });
}
/* Même chose, posé dans host et animé (respiration, poses, scènes). Renvoie l'élément svg. */
function liveEvo(host, stage, opts) { host.innerHTML = evo(stage, opts); const el = host.querySelector('.yumi'); new Blob(el); return el }

/* Barre d'onglets commune : <nav class="tabbar" data-tab="Jeux"></nav> se remplit seule. */
const TABS = ['Yumi', 'Placard', 'Jeux', 'Garde-robe', 'Carnet'];
addEventListener('DOMContentLoaded', () => document.querySelectorAll('nav.tabbar[data-tab]').forEach(n => {
  n.innerHTML = TABS.map(t => `<span class="tab${t === n.dataset.tab ? ' on' : ''}"><i></i>${t}</span>`).join('');
}));

/* Face accessories (glasses, moustache, cheeks…) follow the gaze like the eyes:
   when Yumi turns his head his eyes slide across his body, so what is worn on the face slides
   with them by the same amount, and narrows as it goes round the edge. yumi.js stays untouched. */
{
  const draw = Blob.prototype.draw, rest = Math.cos(.33);
  Blob.prototype.draw = function () {
    draw.call(this);
    const worn = this.el.querySelectorAll('.props > .evo-x');
    if (!worn.length) return;
    let dx = 0, sx = 0;
    for (const sd of [-1, 1]) { const ya = sd * .33 + this.yaw; dx += Math.sin(ya) * Math.cos(this.pitch) * 40.1 - sd * 13; sx += Math.max(.35, Math.cos(ya)) }
    const t = `translate(${(dx / 2).toFixed(2)} ${(Math.sin(this.pitch) * 30).toFixed(2)}) translate(50 45) scale(${(sx / 2 / rest).toFixed(3)} 1) translate(-50 -45)`;
    worn.forEach(g => g.setAttribute('transform', t));
  };
}
