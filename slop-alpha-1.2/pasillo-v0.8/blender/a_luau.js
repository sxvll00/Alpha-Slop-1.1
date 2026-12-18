// Convierte pasillo.json (lo escribe kit.py) y distribucion.py en el ModuleScript Distribucion.lua y en medidas.lua.
// Uso: node a_luau.js <raiz>
const fs = require('fs'), path = require('path'), root = process.argv[2];
const d = JSON.parse(fs.readFileSync(path.join(root, 'pasillo.json'), 'utf8'));
const cat = n => /^(Modulo|Columna|Viga|Techo|GranPuerta|MarcoEnergia)/.test(n) ? 'Arquitectura' : /^Suelo/.test(n) ? 'Suelos' : /^(Cartel|Emblema|Bandera)/.test(n) ? 'Identidad' :
  /^(Soporte|Poste)/.test(n) ? 'Entrenamiento' : /^(Sello|Cristal|Conducto)/.test(n) ? 'Energia' : 'Decoracion';
const anim = { Pergamino1: 'pergamino', Pergamino2: 'pergamino', Bandera1: null, FarolColgante: 'farol', Cadena: 'cadena', Sello: 'sello', Emblema: 'emblema', MarcoEnergia: 'marco', Conducto: 'conducto', Cristal: 'cristal', Guardian: 'guardian',
  Talisman1: 'talisman', Talisman2: 'talisman', Talisman3: 'talisman', Talisman4: 'talisman' };
const names = Object.keys(d.medidas), q = s => JSON.stringify(s);
const col = []; // x, yBase, z, ancho, alto, fondo
for (const s of [-1, 1]) col.push([s * 46, 0, -117, 9, 44, 9], [s * 46, 0, -108.5, 4, 22, 4]);
let o = '-- ModuleScript: ServerScriptService/PasilloDojo/Distribucion\n-- GENERADO por PasilloDojo/blender/a_luau.js a partir de distribucion.py: cambia aquel y vuelve a generarlo.\nlocal D = {}\n';
o += 'D.Piezas = {\n' + d.colocado.map(c => `\t{ p = ${q(c.p)}, x = ${c.x}, y = ${c.y}, z = ${c.z}, ry = ${c.ry}${c.rx ? `, rx = ${c.rx}` : ''}${c.s ? `, s = ${c.s}` : ''} },`).join('\n') + '\n}\n';
o += 'D.Luces = {\n' + d.luces.map(([p, c, r, b]) => `\t{ x = ${p[0]}, y = ${p[1]}, z = ${p[2]}, r = ${c[0]}, g = ${c[1]}, b = ${c[2]}, alcance = ${r}, brillo = ${b} },`).join('\n') + '\n}\n';
o += 'D.Colisiones = {\n' + col.map(c => `\t{ ${c.join(', ')} },`).join('\n') + '\n}\n';
o += 'D.Categoria = {\n' + names.map(n => `\t${n} = ${q(cat(n))},`).join('\n') + '\n}\n';
o += 'D.Animacion = {\n' + names.filter(n => anim[n]).map(n => `\t${n} = ${q(anim[n])},`).join('\n') + '\n}\n';
o += 'D.Necesarias = { ' + names.map(q).join(', ') + ' }\nreturn D\n';
const dir = path.join(root, 'codigo/ServerScriptService/PasilloDojo'); fs.mkdirSync(dir, { recursive: true });
fs.writeFileSync(path.join(dir, 'Distribucion.lua'), o);
const v = a => `Vector3.new(${a.join(', ')})`;
fs.writeFileSync(path.join(root, 'medidas.lua'), 'return {\n' + names.map(n => `\t${n} = { ${Object.entries(d.medidas[n]).map(([m, k]) => `${m} = { s = ${v(k.s)}, c = ${v(k.c)} }`).join(', ')} },`).join('\n') + '\n}\n');
console.log('piezas', d.colocado.length, 'tipos', names.length, 'luces', d.luces.length);
