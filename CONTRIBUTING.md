# 🤝 Contributing to Noctara-Dots

Hey! Thanks for checking out Noctara-Dots. This started as my personal desktop setup, but contributions and new ideas are always welcome.

You don't need to be an expert. Bug fixes, improvements, new features, and documentation updates are all appreciated.

## 💡 What Can You Contribute?

- 🛠 Bug fixes and compatibility improvements
- 🎨 Themes, visual improvements, and shaders
- ⚡ Performance and resource optimizations
- 🧩 New scripts, utilities, and desktop features
- ⌨️ Better configs and keybindings
- 📚 Documentation and installation improvements
- 🪟 Support for additional compositors

## 🪟 Compositor Philosophy

Each compositor has a different purpose in Noctara-Dots. Please keep that direction in mind when contributing.

| Compositor   | Edition   | Direction                                                               |
| :----------- | :-------- | :---------------------------------------------------------------------- |
| **MangoWM**  | Minimal   | Essentials, simple configs, and compatibility.                          |
| **Hyprland** | Essential | Useful features with a clean, customizable foundation.                  |
| **Niri**     | Signature | A complete, productivity-focused desktop experience.                    |
| **Umbriel**  | Showcase  | Full customization, visual experiments, shaders, and animation presets. |

### Where Should New Features Go?

Not every feature needs to be part of the default desktop experience.

For example, Niri is designed around a fully themed but productivity-focused workflow. A useful desktop utility might fit perfectly into its main configuration, while a fun shader or experimental visual effect might not.

For features that don't fit the main direction, use the relevant `extras/` directory:

```text
extras/
├── niri/
│   ├── shaders/
│   ├── animations/
│   └── experimental/
├── hypr/
├── mango/
└── umbriel/
```

This is an example structure. Follow the existing repository layout if the directories differ.

**The general idea:**

- Core features should match the compositor's intended direction.
- Optional visual effects, shaders, and experiments belong in `extras/`.
- Useful extras can be considered for the main configuration later.
- Features should be portable across compositors when technically possible.
- Umbriel is the main playground for new visual experiments.

Don't force a feature into the default setup just because it's cool. Optional is often better than making everyone use it.

## 🚀 How to Contribute

1. Fork the repository.
2. Clone your fork.
3. Create a new branch.
4. Make your changes and test them.
5. Commit and push your changes.
6. Open a pull request.

```bash
git clone https://github.com/YOUR_USERNAME/Noctara-Dots.git
cd Noctara-Dots

git checkout -b feat/your-feature

# Make your changes and test them

git add .
git commit -m "feat: describe your changes"
git push origin feat/your-feature
```

## 📋 Guidelines

- Keep things lightweight and avoid unnecessary dependencies.
- Don't break existing compositor configurations.
- Keep configs and scripts readable.
- Avoid hardcoded personal paths or private information.
- Test changes before submitting them.
- Respect the licenses of third-party projects and assets.
- Clearly document new dependencies and setup requirements.

## 📬 Pull Requests

When opening a PR, please include:

- What you changed.
- Why the change is useful.
- Which compositor(s) you tested it on.
- Screenshots or recordings for visual changes.
- Any new dependencies or setup steps.

For larger features or major changes, open an issue first so we can discuss the idea before implementation.

Not every contribution will necessarily be merged. Changes are reviewed based on usefulness, compatibility, performance, and the overall direction of the project.

## 💜 Thanks!

Every contribution helps make Noctara-Dots better.

Whether you're fixing a tiny bug, adding a useful feature, or making something completely unnecessary but ridiculously cool, thanks for being part of it.

Happy ricing! 🌙
