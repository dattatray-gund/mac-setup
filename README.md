# mac-setup

One-command, reproducible MacBook setup for Java / Spring / Kafka development.

## Configuration
The setup is driven by two main configuration files:
- `Brewfile`: Lists all Homebrew formulae, casks, and Mac App Store apps.
- `Sdkfile`: Lists all SDKMAN candidates (Java, Maven, Gradle, etc.) to be installed.
The script resolves these files relative to `bootstrap.sh`, so you can run it from any directory.

## What's Included
- **Core**: Homebrew, Zsh (Oh My Zsh), Sdkman, etc.
- **Languages/Tools**: Java (via SDKMAN!), Node, Maven, Gradle, Git
- **Infrastructure**: Podman, Terraform, Kubectl, K9S, Helm, etc.
- **Apps**: IntelliJ IDEA, Code, Requestly, Insomnia, Tableplus, etc.

## Prerequisites
- macOS (tested on Sonoma/Ventura)
- Internet connection
- Sudo privileges
- (Recommended) Xcode Command Line Tools (`xcode-select --install`)

## Usage
```bash
git clone git@github.com:dattatray-gund/mac-setup.git
```

Run the bootstrap script
```bash
cd mac-setup
chmod +x bootstrap.sh
./bootstrap.sh
```

## Manual follow-ups
Some apps and tools need manual sign-in or a one-time launch. See `TODO.md`.

## Kafka
```bash
docker compose -f docker/kafka-compose.yml up -d
```

Access Kafka UI at http://localhost:8080
