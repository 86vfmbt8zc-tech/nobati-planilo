import { buildSync } from 'esbuild'; import { readFileSync, writeFileSync } from 'fs'
const js = buildSync({ entryPoints: ['src/app.js'], bundle: true, minify: true, format: 'iife', write: false, target: 'safari17', legalComments: 'none' }).outputFiles[0].text.replaceAll('</script', '<\\/script')
const page = readFileSync('page.html', 'utf8').replace('/*APP*/', () => js)
writeFileSync('terminal.html', page); console.log((page.length / 1024).toFixed(0) + ' KB')
