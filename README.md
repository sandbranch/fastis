<div align="center">
  <img alt="An icon representing a stack of little squared blue sticky notes. The first one, and the second one hinted below, have scribbles over them" src="data/icons/default/hicolor/128.png" />
  <h1>Jorts</h1>
  <h3>Neither jeans nor shorts, just like jorts. A sticky notes app for elementary OS</h3>

  <a href="https://elementary.io">
    <img src="https://ellie-commons.github.io/community-badge.svg" alt="Made for elementary OS">
  </a>
  
<span align="center"> <img class="center" src="data/screenshots/spread.png" alt="Several colourful sticky notes in a spread. Most are covered in scribbles. One in forefront is blue and has the text 'Lovely little colourful squares for all of your notes! 🥰'"></span>
</div>

<br/>



## 🦺 Installation

(did migration from github work?)

You can download and install Jorts from various sources:

[![Get it on AppCenter](https://appcenter.elementary.io/badge.svg?new)](https://appcenter.elementary.io/page.codeberg.elly_code.jorts) 
[<img src="https://flathub.org/api/badge?svg&locale=en" width="160" alt="Download on Flathub">](https://flathub.org/apps/page.codeberg.elly_code.jorts)


On Windows: Grab the Exe installer in Release
Not all releases have an exe, because bundling for Windows and testing it works is a HASSLE.

<br/>


## ❓ Questions, building, etc


You may want to check the [documentation](https://codeberg.org/elly-code/jorts/src/branch/main/docs)

Here it is for [building](https://codeberg.org/elly-code/jorts/src/branch/main/docs/development/building.md)

Issues are all filed [here in the Issues tab](https://codeberg.org/elly-code/jorts/issues)

You can also [come over in matrix](https://matrix.to/#/#elly-code:matrix.org) to talk to me directly


<br/>

## 🛣️ The Future

The app is destined to stay simple. If anything there is already too much in the UI for my comfort, so do not expect /more/

Roadmap:
 - Document stuff good
 - Fix an annoying memory leak where deleted notes linger in memory
 - Use Gtk 4.24 save-state new thing if it ever lands
 - More icon variants
 - Unit testing
 - Co-maintainers would be nice
 - More translations would be nice



## 💝 Donations

On the right you can donate to various contributors:
 - [To teamcons, the main devs and maintainers, on Ko-Fi](https://ko-fi.com/teamcons)
 - [To wpkelso, the author of the modern icon and its variants, on Github](https://github.com/wpkelso/)

<br/>


## 💾 Notes Storage

"saved_state.json" contains all notes in JSON format. The structure is quite simple, it is an array of objects, each representing the data of a sticky note

The app reads from it only during startup (rest of the time it writes in) so you could quite easily swap it up to swap between sets of notes.

The app writes to it everytime there is a sticky note change


<br/>

### If installed from a flatpak (Flathub or elementary OS)

You can get it all by entering in the search bar of your file explorer:

```
~/.var/app/page.codeberg.elly_code.jorts/data/
```

Or typing the below in a terminal, to move it to your Home folder:

```bash
cp ~/.var/app/page.codeberg.elly_code.jorts/data/saved_data.json ~/
```

<br/>


### WINDOWS

Paste in the explorer window:
```
%localappdata%\page.codeberg.elly_code.jorts\
```
<br/>

### UNSUPPORTED PACKAGINGS

Check out in 

```
~/.local/share/page.codeberg.elly_code.jorts/
```

It likely is there
<br/>