// PacOS two-panel layout. Used only when Desktop Layout is explicitly applied.
var top = new Panel;
top.location = "top";
top.height = 30;
top.lengthMode = "fill";
top.alignment = "center";
top.floating = false;
top.floatingApplets = false;
top.opacity = "translucent";
top.hiding = "none";
[
    "local.pacos.systemmenu", "local.pacos.appname", "org.kde.plasma.appmenu", "org.kde.plasma.panelspacer",
    "org.kde.plasma.pager", "org.kde.plasma.marginsseparator", "org.kde.plasma.systemtray",
    "org.kde.plasma.digitalclock", "org.kde.plasma.showdesktop"
].forEach(function(id) { top.addWidget(id); });

var bottom = new Panel;
bottom.location = "bottom";
bottom.height = 104;
bottom.lengthMode = "fit";
bottom.alignment = "center";
bottom.floating = false;
bottom.floatingApplets = false;
bottom.opacity = "translucent";
bottom.hiding = "none";
var dock = bottom.addWidget("local.pacos.dock");
dock.currentConfigGroup = ["General"];
dock.writeConfig("launchers", "applications:systemsettings.desktop,applications:org.kde.discover.desktop,preferred://filemanager,preferred://terminal,preferred://browser,applications:org.kde.kate.desktop,applications:org.kde.spectacle.desktop,applications:org.kde.ark.desktop,applications:org.kde.plasma-systemmonitor.desktop");
dock.writeConfig("iconSize", 48);
dock.writeConfig("magnificationSize", 80);
dock.writeConfig("launcherCategories", false);
