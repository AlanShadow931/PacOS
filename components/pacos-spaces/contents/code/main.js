// SPDX-License-Identifier: MIT
"use strict";
const entries = [];
// Spaces are desktops whose name starts with this prefix. KWin scripts cannot
// translate, so install.sh writes the prefix for the system language; desktops
// named with any known prefix are still recognised after a language change.
const knownPrefixes = ["獨享 · ", "独享 · ", "Space · "];
const prefix = String(readConfig("SpacePrefix", knownPrefixes[0]));
function isSpaceName(name){ return name.startsWith(prefix) || knownPrefixes.some(p=>name.startsWith(p)); }
function spaceOwnedBy(name, cls){ return [prefix].concat(knownPrefixes).some(p=>name.startsWith(p+cls+" · ")); }
// Apps that never get a Space or a work-area correction: a comma-separated
// list of window classes (case-insensitive, partial match), set with
// kwriteconfig6 --file kwinrc --group Script-pacos-spaces --key ExcludedClasses.
// VirtualBox is excluded by default: it re-measures the screen with a
// maximized helper window whenever the work area changes, and crashes in it.
const excluded = String(readConfig("ExcludedClasses", "virtualbox")).toLowerCase()
    .split(",").map(c=>c.trim()).filter(c=>c.length>0);
function isExcluded(w){
    const ids=[String(w.resourceClass||""), String(w.resourceName||"")].map(c=>c.toLowerCase());
    return excluded.some(c=>ids.some(id=>id.indexOf(c)>=0));
}
// A full-screen excluded app (a VM that takes the keyboard) gets a desktop of
// its own so the user's desktop stays reachable. It is not a Space: the Dock
// keeps its reserved strip and the panels stay, so the work area never changes.
const stagePrefix = "⛶ ";
function isStageName(name){ return name.startsWith(stagePrefix); }
let busy = false, hidden = null;
function later(ms,fn) {
    const t = new QTimer();
    t.singleShot = true;
    t.timeout.connect(function(){t.stop();fn();if(typeof t.deleteLater==="function")t.deleteLater();});
    t.start(ms);
}
function exists(d) {return d && workspace.desktops.indexOf(d)>=0;}
function current() {return workspace.currentDesktop;}
function record(w) {return entries.find(e=>e.w===w);}
function at(w,d) {return w.desktops.indexOf(d)>=0;}
function exclusiveAt(d) {return entries.find(e=>e.d===d);}
function ordinaryDesktop(e) {
    if(e && exists(e.home) && !exclusiveAt(e.home)) return e.home;
    return workspace.desktops.find(d=>!exclusiveAt(d) && !isSpaceName(d.name) && !isStageName(d.name));
}
// Only the owner and its attached dialogs belong to an exclusive desktop.
function routeWindow(w) {
    if(!w || busy || record(w) || w.specialWindow || w.onAllDesktops) return;
    if(!w.normalWindow && !w.dialog && !w.transientFor) return;
    const parent=w.transientFor;
    const occupied=entries.find(e=>at(w,e.d));
    let destination=null;
    if(parent && !parent.onAllDesktops && parent.desktops.length>0) {
        // A dialog follows its own parent, including a parent on another Space.
        destination=parent.desktops.filter(exists);
    } else if(occupied && !parent && !w.transient && !w.skipTaskbar) {
        // Respect any already-assigned ordinary desktop. Otherwise return to
        // the desktop from which the exclusive window was entered.
        destination=w.desktops.filter(d=>exists(d) && !exclusiveAt(d));
        if(!destination.length) {
            const home=ordinaryDesktop(occupied);
            if(home) destination=[home];
        }
    }
    if(!destination || !destination.length) return;
    const active=workspace.activeWindow===w;
    const same=destination.length===w.desktops.length && destination.every(d=>at(w,d));
    busy=true;
    try {
        if(!same) w.desktops=destination;
        if(active && !at(w,current()) && destination.length===1 && at(w,destination[0])) {
            workspace.currentDesktop=destination[0];
            workspace.activeWindow=w;
        }
    } finally {busy=false;}
    panels();
}
function panels() {
    const next=entries.some(e=>!e.stage && e.d===current() && !e.w.minimized);
    if (next===hidden) return;
    hidden=next;
    const mode=next?"autohide":"none";
    const code='panels().forEach(function(p){const types=p.widgets().map(w=>w.type);const pacosPanel=types.includes("local.pacos.dock")||types.includes("local.pacos.systemmenu");if(pacosPanel){const target="'+mode+'";if(p.hiding!==target)p.hiding=target;}})';
    callDBus("org.kde.plasmashell","/PlasmaShell","org.kde.PlasmaShell","evaluateScript",code);
}
function finish(e,reason) {
    if (!e || entries.indexOf(e)<0) return;
    entries.splice(entries.indexOf(e),1);
    const here=current()===e.d;
    const home=ordinaryDesktop(e);
    if(reason==="restore" && home && at(e.w,e.d)) e.w.desktops=[home];
    if(here && home && reason!=="move") {
        workspace.currentDesktop=home;
        if(reason==="restore" && !e.w.minimized) workspace.activeWindow=e.w;
    }
    panels();
    // KWin stops the slide when a desktop is removed. Allow it to settle.
    later(1900,function(){
        if(current()===e.d || !exists(e.d) || workspace.desktops.length<2 || e.d.name!==e.name) return;
        if(workspace.windowList().some(w=>!w.specialWindow && at(w,e.d))) return;
        workspace.removeDesktop(e.d);
    });
}
function stage(w) {
    if(busy || record(w) || !w.fullScreen || w.minimized || w.desktops.length!==1 || !at(w,current())) return;
    const home=current(), n=workspace.desktops.length;
    if(exclusiveAt(home)) return;
    const name=stagePrefix+(w.resourceClass||"App").slice(0,32)+" · "+(n+1);
    busy=true;
    try {
        workspace.createDesktop(n,name);
        const d=workspace.desktops[n];
        if(!d || d.name!==name) return;
        const e={w:w,d:d,home:home,name:name,stage:true};
        entries.push(e);
        w.desktops=[d];
        if(!at(w,d)) {finish(e,"move");return;}
        workspace.currentDesktop=d;
        workspace.activeWindow=w;
    } finally {busy=false;}
}
function join(w) {
    if(busy || record(w) || isExcluded(w) || w.fullScreen || w.minimized || w.transient || w.skipTaskbar ||
        w.desktops.length!==1 || !at(w,current()) || workspace.activeWindow!==w) return;
    const home=current(), n=workspace.desktops.length;
    if(exclusiveAt(home)) return;
    const name=prefix+(w.resourceClass||"App").slice(0,32)+" · "+(n+1);
    busy=true;
    try {
        workspace.createDesktop(n,name);
        const d=workspace.desktops[n];
        if(!d || d.name!==name) return;
        const e={w:w,d:d,home:home,name:name};
        entries.push(e);
        w.desktops=[d];
        if(!at(w,d)) {finish(e,"move");return;}
        workspace.currentDesktop=d;
        workspace.activeWindow=w;
        panels();
    } finally {busy=false;}
}
// An ordinary window stays within the work area: after it is moved, resized,
// placed or restored, its title bar is pulled out from under the top panel,
// its bottom edge back above a Dock that reserves the screen bottom, and its
// sides out of a Dock that reserves the left or right edge. Maximized windows
// have their own desktop and are left alone.
function keepInWorkArea(w) {
    // Layer-shell surfaces (the Dock itself) also report normalWindow, but
    // cannot be moved; they are placed by their anchors.
    if(!w || !w.normalWindow || !w.moveable || w.specialWindow || w.fullScreen || w.maximizeMode!==0 || record(w) || isExcluded(w)) return;
    const a=workspace.clientArea(KWin.MaximizeArea,w), s=workspace.clientArea(KWin.ScreenArea,w), g=w.frameGeometry;
    let x=g.x, y=g.y, width=g.width, height=g.height;
    const bottom=a.y+a.height, right=a.x+a.width;
    // Without the title bar in reach the window cannot be dragged back.
    if(a.y>s.y && y<a.y) y=a.y;
    if(y+height>bottom){height=Math.min(height,a.height); y=Math.max(a.y,bottom-height);}
    // Only an edge something reserves: elsewhere a window may hang off the
    // screen side, as before.
    if(a.x>s.x && x<a.x){width=Math.min(width,a.width); x=a.x;}
    if(right<s.x+s.width && x+width>right){width=Math.min(width,a.width); x=Math.max(a.x,right-width);}
    if(x===g.x && y===g.y && width===g.width && height===g.height) return;
    w.frameGeometry={x:x,y:y,width:width,height:height};
}
function watch(w) {
    if(!w.normalWindow || w.specialWindow) return;
    let alive=true, was=w.maximizeMode===3;
    w.maximizedChanged.connect(function(){
        const now=w.maximizeMode===3;
        if(now===was) return;
        was=now;
        later(50,function(){
            if(!alive || w.fullScreen || (w.maximizeMode===3)!==now) return;
            if(now) {
                routeWindow(w);
                join(w);
            } else {
                finish(record(w),"restore");
                // A window that opened maximized has no earlier place, so KWin
                // restores it within the work area of its Space, where the
                // panels were hidden: at the very top, under the top panel once
                // it is back. Fix it after the panels have returned.
                later(400,function(){if(alive) keepInWorkArea(w);});
                later(1200,function(){if(alive) keepInWorkArea(w);});
            }
        });
    });
    w.interactiveMoveResizeFinished.connect(function(){keepInWorkArea(w);});
    w.fullScreenChanged.connect(function(){
        const e=record(w);
        if(w.fullScreen) {
            if(isExcluded(w)) later(50,function(){if(alive && w.fullScreen) stage(w);});
        } else if(e && (e.stage || w.maximizeMode!==3)) finish(e,"restore");
    });
    w.desktopsChanged.connect(function(){
        const e=record(w);
        if(e && !busy && (!at(w,e.d)||w.desktops.length!==1)) finish(e,"move");
    });
    w.minimizedChanged.connect(function(){
        const e=record(w);
        if(!e) return;
        if(w.minimized && current()===e.d && exists(e.home)) workspace.currentDesktop=e.home;
        panels();
    });
    workspace.windowRemoved.connect(function(dead){
        if(dead!==w)return;
        alive=false;
        finish(record(w),"close");
    });
}
// Recover dedicated desktops after a script reload.
const fallbackHome=workspace.desktops.find(d=>!isSpaceName(d.name) && !isStageName(d.name));
if(fallbackHome) workspace.desktops.forEach(d=>{
    if(isStageName(d.name)) {
        const owners=workspace.windowList().filter(w=>w.fullScreen && w.desktops.length===1 && at(w,d));
        if(owners.length===1) entries.push({w:owners[0],d:d,home:fallbackHome,name:d.name,stage:true});
        return;
    }
    if(!isSpaceName(d.name)) return;
    const candidates=workspace.windowList().filter(w=>w.normalWindow && w.desktops.length===1 && at(w,d) && w.maximizeMode===3 && spaceOwnedBy(d.name, (w.resourceClass||"App").slice(0,32)));
    if(candidates.length===1) entries.push({w:candidates[0],d:d,home:fallbackHome,name:d.name});
});
workspace.windowList().forEach(watch);
workspace.windowAdded.connect(function(w){
    watch(w);
    // Desktop assignment and activation can settle after windowAdded.
    later(50,function(){
        if(workspace.windowList().indexOf(w)<0) return;
        routeWindow(w);
        if(w.fullScreen && isExcluded(w)) stage(w);
        else if(w.normalWindow && w.maximizeMode===3) join(w);
        else keepInWorkArea(w);
    });
});
workspace.windowActivated.connect(function(w){
    routeWindow(w);
});
workspace.currentDesktopChanged.connect(panels);
workspace.desktopsChanged.connect(function(){
    if(!busy) entries.slice().forEach(e=>{if(!exists(e.d))finish(e,"move");});
});
later(1400,panels);
