#!/usr/bin/env python3
"""marwatu-obmenu.py - reads and edits Openbox's root menu (menu.xml). python3 standard library only.

    marwatu-obmenu.py <menu.xml> get                          the root menu as a flat list with depth: { path, type, label, command, depth }
    marwatu-obmenu.py <menu.xml> additem <parent> <label> <command ...>
    marwatu-obmenu.py <menu.xml> addsep <parent>
    marwatu-obmenu.py <menu.xml> addmenu <parent> <label>     a new empty submenu
    marwatu-obmenu.py <menu.xml> set <path> <label> [<command ...>]
    marwatu-obmenu.py <menu.xml> move <path> <-1|1>
    marwatu-obmenu.py <menu.xml> del <path>

A path is the position inside the menu: "2" = third entry of the root menu, "2/0" = first entry of the submenu there. The parent of
an entry of the root menu is "" (empty, written as "-"). Same care as marwatu-obrc.py: layout and comments stay, one copy of the
original is kept as menu.xml.marwatu-bak, and Openbox is asked to read the menu again.
"""
import importlib.util
import json
import os
import re
import sys
import xml.etree.ElementTree as ET

here = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location('marwatu_obrc', os.path.join(here, 'marwatu-obrc.py'))
obrc = importlib.util.module_from_spec(spec)
spec.loader.exec_module(obrc)
Fail = obrc.Fail


class Menu(obrc.Rc):
    ROOT = 'openbox_menu'
    NS = 'http://openbox.org/'
    SYSTEM = ['/etc/xdg/openbox/menu.xml', '/usr/local/etc/xdg/openbox/menu.xml', '/usr/share/openbox/menu.xml']

    ENTRY = ('item', 'separator', 'menu')

    def entries(self, menu):
        return [c for c in menu if isinstance(c.tag, str) and c.tag.replace(self.ns, '') in self.ENTRY]

    def definition(self, mid):
        for m in self.kids(self.root, 'menu'):
            if m.get('id') == mid and (len(m) or m.get('execute') is None):
                return m
        return None

    def top(self):
        m = self.definition('root-menu')
        if m is None:
            raise Fail('menu.xml has no root-menu')
        return m

    def is_ref(self, el):
        return el.tag == self.t('menu') and len(self.entries(el)) == 0 and el.get('execute') is None and el.get('label') is None

    def container(self, path):
        """the <menu> element a path (of a submenu, or "" / "-" for the root menu) leads to"""
        m = self.top()
        for part in [p for p in path.split('/') if p not in ('', '-')]:
            kids = self.entries(m)
            i = int(part)
            if not 0 <= i < len(kids) or kids[i].tag != self.t('menu'):
                raise Fail('no such submenu')
            el = kids[i]
            if self.is_ref(el):
                el = self.definition(el.get('id')) or el
            m = el
        return m

    def locate(self, path):
        parts = [p for p in path.split('/') if p not in ('', '-')]
        if not parts:
            raise Fail('no such entry')
        parent = self.container('/'.join(parts[:-1]))
        kids = self.entries(parent)
        i = int(parts[-1])
        if not 0 <= i < len(kids):
            raise Fail('no such entry')
        return parent, kids[i]

    def command_of(self, el):
        for a in el.iter(self.t('action')):
            if a.get('name') == 'Execute':
                for k in ('command', 'execute'):
                    c = self.child(a, k)
                    if c is not None and (c.text or '').strip():
                        return c.text.strip()
            return 'Action: ' + (a.get('name') or '')
        return ''

    def flat(self, menu, prefix, depth, out, seen):
        for i, el in enumerate(self.entries(menu)):
            path = (prefix + '/' if prefix else '') + str(i)
            kind = el.tag.replace(self.ns, '')
            if kind == 'separator':
                out.append({'path': path, 'type': 'separator', 'label': el.get('label') or '', 'command': '', 'depth': depth})
            elif kind == 'item':
                out.append({'path': path, 'type': 'item', 'label': el.get('label') or '', 'command': self.command_of(el), 'depth': depth})
            elif el.get('execute') is not None:
                out.append({'path': path, 'type': 'pipe', 'label': el.get('label') or el.get('id') or '', 'command': el.get('execute'), 'depth': depth})
            else:
                target = self.definition(el.get('id')) if self.is_ref(el) else el
                label = el.get('label') or (target.get('label') if target is not None else '') or el.get('id') or ''
                out.append({'path': path, 'type': 'menu' if target is not None else 'ref', 'label': label,
                            'command': '' if target is not None else ('built into Openbox' if str(el.get('id')).startswith('client-') else 'not defined here: ' + str(el.get('id'))), 'depth': depth})
                if target is not None and depth < 3 and id(target) not in seen:
                    self.flat(target, path, depth + 1, out, seen | {id(target)})


def attr_ok(v):
    if re.search(r'[\x00<]', v):
        raise Fail('not allowed in a menu text')
    return v


def main(a):
    if len(a) < 3:
        print(__doc__)
        return 2
    path, cmd, args = a[1], a[2], a[3:]
    try:
        m = Menu(path)
        if cmd == 'get':
            out = []
            m.flat(m.top(), '', 0, out, {id(m.top())})
            return obrc.out({'ok': True, 'path': m.path, 'exists': m.exists, 'source': m.source, 'entries': out})
        if cmd == 'additem' and len(args) >= 3:
            parent = m.container(args[0])
            el = ET.Element(m.t('item'))
            el.set('label', attr_ok(args[1]))
            act = ET.SubElement(el, m.t('action'))
            act.set('name', 'Execute')
            ET.SubElement(act, m.t('command')).text = ' '.join(args[2:])
            m.add(parent, el)
        elif cmd == 'addsep' and len(args) == 1:
            m.add(m.container(args[0]), ET.Element(m.t('separator')))
        elif cmd == 'addmenu' and len(args) == 2:
            parent = m.container(args[0])
            el = ET.Element(m.t('menu'))
            slug = re.sub(r'[^a-z0-9]+', '-', args[1].lower()).strip('-') or 'menu'
            n, ids = 0, {x.get('id') for x in m.root.iter(m.t('menu'))}
            while 'marwatu-' + slug + ('' if n == 0 else '-' + str(n)) in ids:
                n += 1
            el.set('id', 'marwatu-' + slug + ('' if n == 0 else '-' + str(n)))
            el.set('label', attr_ok(args[1]))
            m.add(parent, el)
        elif cmd == 'set' and len(args) >= 2:
            _, el = m.locate(args[0])
            if el.tag == m.t('separator'):
                raise Fail('a separator has no label')
            el.set('label', attr_ok(args[1]))
            if len(args) > 2:
                if el.tag == m.t('item'):
                    for act in el.iter(m.t('action')):
                        if act.get('name') == 'Execute':
                            c = m.child(act, 'command')
                            if c is None:
                                c = m.child(act, 'execute')
                            if c is None:
                                c = ET.SubElement(act, m.t('command'))
                            c.text = ' '.join(args[2:])
                            break
                    else:
                        raise Fail('this item does not start a program')
                elif el.get('execute') is not None:
                    el.set('execute', attr_ok(' '.join(args[2:])))
        elif cmd == 'move' and len(args) == 2:
            parent, el = m.locate(args[0])
            kids = list(parent)
            ents = m.entries(parent)
            j = ents.index(el) + (-1 if int(args[1]) < 0 else 1)
            if not 0 <= j < len(ents):
                raise Fail('already at the end')
            i, k = kids.index(el), kids.index(ents[j])
            tails = [c.tail for c in kids]               # whitespace stays at its position, not with the element
            kids[i], kids[k] = kids[k], kids[i]
            for c, t in zip(kids, tails):
                c.tail = t
            parent[:] = kids
        elif cmd == 'del' and len(args) == 1:
            parent, el = m.locate(args[0])
            m.remove(parent, el)
        else:
            print(__doc__)
            return 2
        return obrc.out({'ok': True, 'changed': m.save()})
    except Fail as e:
        return obrc.out({'ok': False, 'error': str(e)})
    except (OSError, ValueError, ET.ParseError) as e:
        return obrc.out({'ok': False, 'error': str(e)})


if __name__ == '__main__':
    sys.exit(main(sys.argv))
