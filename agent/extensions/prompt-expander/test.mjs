import assert from 'node:assert/strict';
import { mkdirSync, mkdtempSync, renameSync, rmSync, symlinkSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import test from 'node:test';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { registerExpander } from './expand.ts';

const core = process.env.PI_CORE;
assert.ok(core, 'Set PI_CORE to the installed pi-coding-agent/dist/core directory');
const fromCore = file => import(pathToFileURL(join(core, file)));
const { parseFrontmatter } = await fromCore('../utils/frontmatter.js');
const { expandPromptTemplate, loadPromptTemplates } = await fromCore('prompt-templates.js');
const { loadSkills } = await fromCore('skills.js');

const fields = '${1:-draft}|$2|${@:2:2}|${@:3}|${@:-none}|$ARGUMENTS';
const prompt = body => `---\ndescription: Editing fixture\n---\n${body}`;

async function fixture(t) {
    const root = mkdtempSync(join(tmpdir(), 'pi-prompt-expander-'));
    t.after(() => rmSync(root, { force: true, recursive: true }));
    const agentDir = join(root, 'agent');
    function put(file, content) {
        const path = join(agentDir, file);
        mkdirSync(dirname(path), { recursive: true });
        writeFileSync(path, content);
        return path;
    }
    function skill(name, body) {
        return put(`skills/${name}/SKILL.md`,
            `---\nname: ${name}\ndescription: Help edit prose\n---\n${body}`);
    }
    const style = skill('style', 'Use short sentences. Literal $1 and $@.');
    skill('spelling', 'Keep original spelling.');
    const edit = put('prompts/edit.md', prompt('/skill:style\n/skill:spelling Check $1\n\nText: ${@:-none}'));
    put('prompts/summary.md', prompt('/skill:style\n' + fields));
    put('prompts/model.md', prompt('/skill:style'));
    put('prompts/native.md', '---\ndescription: Previously unmarked\nprompt-expander: false\n---\n/skill:style\n$1');
    put('prompts/plain.md', prompt('Plain $1'));

    // Exercise Pi's actual resource metadata, but isolate discovery to this fixture.
    const options = { agentDir, cwd: root, includeDefaults: true, promptPaths: [], skillPaths: [] };
    const { templates } = loadPromptTemplates(options);
    const { skills } = loadSkills(options);
    const commands = [
        ...templates.map(({ name, sourceInfo }) => ({ name, sourceInfo, source: 'prompt' })),
        ...skills.map(({ name, sourceInfo }) => ({ name: `skill:${name}`, sourceInfo, source: 'skill' })),
    ];
    const notifications = [];
    const ctx = { hasUI: true, ui: { notify: message => notifications.push(message) } };
    let input;
    await registerExpander({
        on(name, fn) { assert.equal(name, 'input'); input = fn; },
        getCommands: () => commands,
    }, agentDir, core, parseFrontmatter);
    const run = (text, extra = {}) => input({ text, source: 'interactive', ...extra }, ctx);
    return { run, commands, notifications, style, edit, root, ctx };
}

test('two bundled templates use distinct leading skill lists and keep images', async t => {
    const { run, style, notifications } = await fixture(t);
    const images = [{ type: 'image', data: 'unused', mimeType: 'image/png' }];
    const result = run('/edit "chapter one" today', { images, source: 'rpc' });
    assert.equal(result.action, 'transform');
    assert.equal(result.images, images);
    assert.ok(result.text.startsWith(`<skill name="style" location="${style}">`));
    assert.match(result.text, /Literal \$1 and \$@\.[\s\S]*<skill name="spelling"/);
    assert.match(result.text, /Check chapter one\n\nText: chapter one today$/);
    assert.doesNotMatch(result.text, /^(?:prompt-expander:|description:|\/skill:)/m);
    assert.match(run('/edit').text, /Text: none$/);
    assert.doesNotMatch(run('/summary').text, /<skill name="spelling"/);
    assert.deepEqual(notifications, []);
});

test('the current bundled IDR template and skills need no opt-in edits', async t => {
    const agentDir = fileURLToPath(new URL('../../', import.meta.url));
    const root = mkdtempSync(join(tmpdir(), 'pi-prompt-expander-current-'));
    t.after(() => rmSync(root, { force: true, recursive: true }));
    const options = { agentDir, cwd: root, includeDefaults: true, promptPaths: [], skillPaths: [] };
    const { templates } = loadPromptTemplates(options);
    const { skills } = loadSkills(options);
    const commands = [
        ...templates.map(({ name, sourceInfo }) => ({ name, sourceInfo, source: 'prompt' })),
        ...skills.map(({ name, sourceInfo }) => ({ name: `skill:${name}`, sourceInfo, source: 'skill' })),
    ];
    let input;
    await registerExpander({
        on(_name, fn) { input = fn; },
        getCommands: () => commands,
    }, agentDir, core, parseFrontmatter);
    const result = input({ text: '/idr-iteration continue from diagnostic 530', source: 'interactive' },
        { hasUI: true, ui: { notify: assert.fail } });
    assert.equal(result.action, 'transform');
    assert.match(result.text, /<skill name="memory-management"/);
    assert.match(result.text, /<skill name="diameter-idr-research"/);
    assert.match(result.text, /Continuity note: continue from diagnostic 530$/);
    assert.doesNotMatch(result.text, /^\/skill:/m);
});

test('template arguments match native Pi quoting, defaults, slices and literal dollars', async t => {
    const { run } = await fixture(t);
    for (const raw of ['', '"" two', '"two words" three four five', `doesn't 'need quotes'`,
        '"say \\"hello\\""', '"unclosed quote', '"$& $@ $1"', 'one\ntwo']) {
        const text = `/summary ${raw}`;
        const expected = expandPromptTemplate(text, [{ name: 'summary', content: fields }]);
        assert.ok(run(text).text.endsWith('</skill>\n\n' + expected), raw);
    }
});

test('arguments, skill bodies and later example lines cannot introduce directives', async t => {
    const { run, edit, style } = await fixture(t);
    writeFileSync(edit, prompt('/skill:style\n$1\nExample:\n/skill:spelling'));
    writeFileSync(style, '---\nname: style\ndescription: Help edit prose\n---\n/skill:missing\n$1');
    const result = run('/edit "line one\n/skill:spelling"');
    assert.match(result.text, /\/skill:missing\n\$1\n<\/skill>/);
    assert.ok(result.text.endsWith('line one\n/skill:spelling\nExample:\n/skill:spelling'));
    assert.equal(result.text.match(/<skill /g).length, 1);
    assert.equal(expandPromptTemplate(result.text, [{ name: 'edit', content: 'wrong' }]), result.text);
});

test('all bundled templates expand while unrelated input and collisions pass through', async t => {
    const { run, commands, notifications } = await fixture(t);
    for (const text of ['hello', ' /edit', '/edit-more', '/skill:style', '/../edit', '/model']) {
        assert.deepEqual(run(text), { action: 'continue' });
    }
    assert.equal(run('/plain hello').text, 'Plain hello');
    assert.match(run('/native hello').text, /<skill name="style"[\s\S]*\n\nhello$/);
    assert.equal(run('/edit', { source: 'extension' }).action, 'continue');
    commands.unshift({ source: 'extension', name: 'edit' });
    assert.equal(run('/edit').action, 'continue');
    commands.push(commands.find(command => command.name === 'summary'));
    assert.equal(run('/summary').action, 'continue');
    assert.deepEqual(notifications, []);
});

test('only the selected top-level bundled template is eligible', async t => {
    const { run, commands, root, notifications } = await fixture(t);
    const cmd = commands.find(command => command.name === 'edit');
    const original = cmd.sourceInfo;
    for (const change of [{ scope: 'project' }, { origin: 'package' }, { path: join(root, 'other/edit.md') },
        { path: join(dirname(original.path), 'nested/edit.md') }]) {
        cmd.sourceInfo = { ...original, ...change };
        assert.equal(run('/edit').action, 'continue');
    }
    commands.splice(commands.indexOf(cmd), 1);
    assert.equal(run('/edit').action, 'continue');
    assert.deepEqual(notifications, []);
});

test('missing, dynamic and shadowed skill references fail without partial output', async t => {
    const { run, edit, commands } = await fixture(t);
    for (const name of ['missing', '$1', '../style']) {
        writeFileSync(edit, prompt(`/skill:style\n/skill:${name}`));
        assert.deepEqual(run('/edit spelling'), { action: 'handled' });
    }
    commands.find(command => command.name === 'skill:style').sourceInfo.scope = 'project';
    assert.deepEqual(run('/summary'), { action: 'handled' });
});

test('missing files and redirected template or skill paths fail closed', async t => {
    const { run, style, edit, root, notifications } = await fixture(t);
    const otherSkill = join(root, 'other-skill.md');
    renameSync(style, otherSkill);
    assert.equal(run('/summary').action, 'handled');
    symlinkSync(otherSkill, style);
    assert.equal(run('/summary').action, 'handled');
    rmSync(style);
    renameSync(otherSkill, style);
    const otherPrompt = join(root, 'other-prompt.md');
    renameSync(edit, otherPrompt);
    symlinkSync(otherPrompt, edit);
    assert.equal(run('/edit').action, 'handled');
    assert.equal(notifications.length, 3);
});

test('rejects sensitive or oversized input without disclosing it, even without UI', async t => {
    const { run, notifications, ctx } = await fixture(t);
    for (const value of ['token=example', '"api_key=example"', 'Bearer example',
        'Frame 1: 102 bytes on wire', 'é'.repeat(8193)]) {
        assert.deepEqual(run('/edit ' + value), { action: 'handled' });
    }
    assert.equal(notifications.length, 5);
    assert.doesNotMatch(notifications.join(' '), /example|Frame|é/);
    ctx.hasUI = false;
    assert.deepEqual(run('/edit password=example'), { action: 'handled' });
    assert.equal(notifications.length, 5);
    assert.equal(run('/edit summarize the spelling guide').action, 'transform');
});
