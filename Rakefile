require "json"

namespace :dotslash do
  # The tag recorded in an existing bin/<name>, or nil when it has yet to be
  # generated.
  def dotslash_tag(file)
    return nil unless File.exist?(file)

    providers = JSON.parse(File.read(file).sub(/\A#!.*\n/, ""))
      .dig("platforms", "macos-aarch64", "providers") || []
    provider = providers.find { |p| p["type"] == "github-release" }
    provider && provider["tag"]
  rescue JSON::ParserError
    nil
  end

  # Writes bin/<name> from either `dotslash:`, a DotSlash file the release
  # publishes, or `assets:`, a lambda from the tag to a hash of DotSlash
  # platform to asset name. `path:` goes only with `assets:`: the executable
  # inside each asset, or a lambda from the asset name to it.
  def update_dotslash_release(name:, repo:, tag: nil, **source)
    unless tag
      tag = JSON.parse(`gh release view --repo #{repo} --json tagName`)["tagName"]
    end

    contents = case source
               in { dotslash: String => asset, **nil }
                 download_dotslash(repo:, tag:, asset:)
               in { assets: Proc => assets, path: String | Proc => path, **nil }
                 generate_dotslash(name:, repo:, tag:, assets:, path:)
               in { assets: Proc => assets, **nil }
                 generate_dotslash(name:, repo:, tag:, assets:, path: name)
               else
                 raise ArgumentError, "#{name}: pass dotslash:, or assets: with an optional path:, not #{source}"
               end

    file = "bin/#{name}"
    previous_tag = dotslash_tag(file)
    unchanged = File.exist?(file) && File.read(file) == contents
    File.write(file, contents) unless unchanged

    puts(if previous_tag.nil?
           "#{name}: added #{tag}"
         elsif unchanged
           "#{name}: up to date (#{tag})"
         elsif previous_tag == tag
           "#{name}: regenerated (#{tag})"
         else
           "#{name}: #{previous_tag} → #{tag}"
         end)
  end

  def download_dotslash(repo:, tag:, asset:)
    contents = `gh release download #{tag} --repo #{repo} --pattern #{asset} --output -`
    raise "downloading #{asset} from #{repo} #{tag} failed" unless $?.success?
    unless contents.start_with?("#!/usr/bin/env dotslash")
      raise "#{asset} in #{repo} #{tag} is not a DotSlash file"
    end

    contents
  end

  def generate_dotslash(name:, repo:, tag:, assets:, path:)
    platforms = assets.call(tag).transform_values do |asset_name|
      url = "https://github.com/#{repo}/releases/download/#{tag}/#{asset_name}"
      output = `dotslash -- create-url-entry #{url}`
      raise "create-url-entry failed for #{url}" unless $?.success?

      entry = JSON.parse(output)

      platform = {
        size: entry["size"],
        hash: "blake3",
        digest: entry["digest"],
        path: path.respond_to?(:call) ? path.call(asset_name) : path,
        providers: [
          { url: url },
          { type: "github-release", repo: "https://github.com/#{repo}", tag: tag, name: asset_name },
        ],
      }
      platform[:format] = entry["format"] if entry["format"] && !entry["format"].start_with?("TODO")
      platform
    end

    "#!/usr/bin/env dotslash\n\n#{JSON.pretty_generate({ name:, platforms: })}\n"
  end

  desc "Update jq"
  task(:jq) do
    update_dotslash_release(name: "jq", repo: "jqlang/jq", assets: ->(_tag) {
      {
        "macos-aarch64" => "jq-macos-arm64",
        "linux-aarch64" => "jq-linux-arm64",
        "linux-x86_64" => "jq-linux-amd64",
      }
    })
  end

  desc "Update jj"
  task(:jj) do
    update_dotslash_release(name: "jj", repo: "jj-vcs/jj", assets: ->(tag) {
      {
        "macos-aarch64" => "jj-#{tag}-aarch64-apple-darwin.tar.gz",
        "linux-aarch64" => "jj-#{tag}-aarch64-unknown-linux-musl.tar.gz",
        "linux-x86_64" => "jj-#{tag}-x86_64-unknown-linux-musl.tar.gz",
      }
    })
  end

  desc "Update just"
  task(:just) do
    update_dotslash_release(name: "just", repo: "casey/just", assets: ->(tag) {
      {
        "macos-aarch64" => "just-#{tag}-aarch64-apple-darwin.tar.gz",
        "linux-aarch64" => "just-#{tag}-aarch64-unknown-linux-musl.tar.gz",
        "linux-x86_64" => "just-#{tag}-x86_64-unknown-linux-musl.tar.gz",
      }
    })
  end

  desc "Update fzf"
  task(:fzf) do
    update_dotslash_release(name: "fzf", repo: "junegunn/fzf", assets: ->(tag) {
      version = tag.delete_prefix("v")
      {
        "macos-aarch64" => "fzf-#{version}-darwin_arm64.tar.gz",
        "linux-aarch64" => "fzf-#{version}-linux_arm64.tar.gz",
        "linux-x86_64" => "fzf-#{version}-linux_amd64.tar.gz",
      }
    })
  end

  desc "Update zizmor"
  task(:zizmor) do
    update_dotslash_release(name: "zizmor", repo: "zizmorcore/zizmor", assets: ->(_tag) {
      {
        "macos-aarch64" => "zizmor-aarch64-apple-darwin.tar.gz",
        "linux-aarch64" => "zizmor-aarch64-unknown-linux-gnu.tar.gz",
        "linux-x86_64" => "zizmor-x86_64-unknown-linux-gnu.tar.gz",
      }
    })
  end

  desc "Update sops"
  task(:sops) do
    update_dotslash_release(name: "sops", repo: "getsops/sops", assets: ->(tag) {
      {
        "macos-aarch64" => "sops-#{tag}.darwin.arm64",
        "linux-aarch64" => "sops-#{tag}.linux.arm64",
        "linux-x86_64" => "sops-#{tag}.linux.amd64",
      }
    })
  end

  age_assets = ->(tag) {
    {
      "macos-aarch64" => "age-#{tag}-darwin-arm64.tar.gz",
      "linux-aarch64" => "age-#{tag}-linux-arm64.tar.gz",
      "linux-x86_64" => "age-#{tag}-linux-amd64.tar.gz",
    }
  }

  desc "Update age"
  task(:age) do
    update_dotslash_release(name: "age", repo: "FiloSottile/age", assets: age_assets, path: "age/age")
  end

  desc "Update age-keygen"
  task("age-keygen") do
    update_dotslash_release(name: "age-keygen", repo: "FiloSottile/age", assets: age_assets, path: "age/age-keygen")
  end

  desc "Update tree-sitter"
  task(:tree_sitter) do
    update_dotslash_release(name: "tree-sitter", repo: "tree-sitter/tree-sitter", assets: ->(_tag) {
      {
        "macos-aarch64" => "tree-sitter-macos-arm64.gz",
        "linux-aarch64" => "tree-sitter-linux-arm64.gz",
        "linux-x86_64" => "tree-sitter-linux-x64.gz",
      }
    })
  end

  desc "Update ramekin"
  task(:ramekin) do
    update_dotslash_release(name: "ramekin", repo: "kejadlen/ramekin", dotslash: "ramekin")
  end

  desc "Update cq"
  task(:cq) do
    update_dotslash_release(name: "cq", repo: "technicalpickles/cq", dotslash: "cq")
  end

  desc "Update fry"
  task(:fry) do
    update_dotslash_release(name: "fry", repo: "kejadlen/fry", dotslash: "fry")
  end

  desc "Update gh"
  task(:gh) do
    path = ->(asset) { "#{asset.delete_suffix(".tar.gz").delete_suffix(".zip")}/bin/gh" }
    update_dotslash_release(name: "gh", repo: "cli/cli", path:, assets: ->(tag) {
      version = tag.delete_prefix("v")
      {
        "macos-aarch64" => "gh_#{version}_macOS_arm64.zip",
        "linux-aarch64" => "gh_#{version}_linux_arm64.tar.gz",
        "linux-x86_64" => "gh_#{version}_linux_amd64.tar.gz",
      }
    })
  end

  desc "Update ranger"
  task(:ranger) do
    update_dotslash_release(name: "ranger", repo: "kejadlen/ranger", dotslash: "ranger")
  end

  desc "Update frork"
  task(:frork) do
    update_dotslash_release(name: "frork", repo: "kejadlen/frork", dotslash: "frork")
  end

  desc "Update zoxide"
  task(:zoxide) do
    update_dotslash_release(name: "zoxide", repo: "ajeetdsouza/zoxide", assets: ->(tag) {
      version = tag.delete_prefix("v")
      {
        "macos-aarch64" => "zoxide-#{version}-aarch64-apple-darwin.tar.gz",
        "linux-aarch64" => "zoxide-#{version}-aarch64-unknown-linux-musl.tar.gz",
        "linux-x86_64" => "zoxide-#{version}-x86_64-unknown-linux-musl.tar.gz",
      }
    })
  end

  desc "Update prime-agent"
  task(:"prime-agent") do
    update_dotslash_release(name: "prime-agent", repo: "PrimeIntellect-ai/prime-agent", assets: ->(tag) {
      version = tag.delete_prefix("v")
      {
        "macos-aarch64" => "prime-agent-#{version}-darwin-arm64.tar.gz",
        "linux-aarch64" => "prime-agent-#{version}-linux-arm64.tar.gz",
        "linux-x86_64" => "prime-agent-#{version}-linux-x64.tar.gz",
      }
    })
  end

  desc "Update yt-dlp"
  task(:"yt-dlp") do
    update_dotslash_release(name: "yt-dlp", repo: "yt-dlp/yt-dlp", assets: ->(_tag) {
      {
        "macos-aarch64" => "yt-dlp_macos",
        "linux-aarch64" => "yt-dlp_musllinux_aarch64",
        "linux-x86_64" => "yt-dlp_musllinux",
      }
    })
  end

  desc "Update direnv"
  task(:direnv) do
    update_dotslash_release(name: "direnv", repo: "direnv/direnv", assets: ->(_tag) {
      {
        "macos-aarch64" => "direnv.darwin-arm64",
        "linux-aarch64" => "direnv.linux-arm64",
        "linux-x86_64" => "direnv.linux-amd64",
      }
    })
  end

  desc "Update viri"
  task(:viri) do
    update_dotslash_release(name: "viri", repo: "kejadlen/viridian", dotslash: "viri")
  end

  desc "Update jeans"
  task(:jeans) do
    update_dotslash_release(name: "jeans", repo: "kejadlen/jeans", dotslash: "jeans")
  end

  desc "Update rumdl"
  task(:rumdl) do
    update_dotslash_release(name: "rumdl", repo: "rvben/rumdl", assets: ->(tag) {
      {
        "macos-aarch64" => "rumdl-#{tag}-aarch64-apple-darwin.tar.gz",
        "linux-aarch64" => "rumdl-#{tag}-aarch64-unknown-linux-musl.tar.gz",
        "linux-x86_64" => "rumdl-#{tag}-x86_64-unknown-linux-musl.tar.gz",
      }
    })
  end

  desc "Update all dotslash files"
  task all: %i[
    age
    age-keygen
    cq
    direnv
    frork
    fry
    fzf
    gh
    jeans
    jj
    jq
    just
    prime-agent
    ramekin
    ranger
    rumdl
    sops
    tree_sitter
    viri
    yt-dlp
    zizmor
    zoxide
  ]
end

namespace :nix do
  def nix_profile_entries
    JSON.parse(`nix profile list --json`).fetch("elements").keys
  end

  desc "Add the nix profile from flake.nix"
  task :install do
    sh "nix", "profile", "add", "#{__dir__}#profile"
    Rake::Task["nix:apps"].invoke
  end

  desc "Rebuild the nix profile from flake.nix"
  task :upgrade do
    sh "nix profile upgrade profile"
    sh "nix profile upgrade personal" if nix_profile_entries.include?("personal")
    Rake::Task["nix:apps"].invoke
  end

  desc "Add the personal-Mac apps from flake.nix"
  task :personal do
    sh "nix", "profile", "add", "#{__dir__}#personal"
    Rake::Task["nix:apps"].invoke
  end

  # Store paths change on every upgrade and Spotlight skips symlinks, so
  # launchers need real copies at a fixed path. If this gets annoying, go
  # back to Homebrew casks for macOS apps.
  desc "Copy nix profile apps into ~/Applications/Nix Apps"
  task :apps do
    src = File.expand_path("~/.nix-profile/Applications")
    dest = File.expand_path("~/Applications/Nix Apps")
    # Only the profile's links into the store are "unsafe"; links inside a
    # bundle stay links, which keeps code signatures valid.
    # Every store file has the same mtime, so rsync's size+mtime check skips
    # changed files that kept their size; --checksum compares contents.
    sh "rsync", "-a", "--checksum", "--copy-unsafe-links", "--delete", "#{src}/", "#{dest}/"
    # Store files are read-only, so the next --delete would fail without this.
    sh "chmod", "-R", "u+w", dest
  end

  desc "Update flake.lock and rebuild the nix profile"
  task :update do
    sh "nix flake update"
    Rake::Task["nix:upgrade"].invoke
  end

  # A month of generations keeps a rollback around for a bad upgrade.
  desc "Delete profile generations older than 30 days and collect garbage"
  task :gc do
    sh "nix-collect-garbage", "--delete-older-than", "30d"
  end
end

namespace :nvim do
  # Runs Ex commands in a headless Neovim with the full config loaded, so
  # vim.pack knows which plugins are active. Neovim exits 0 even after an
  # error, so check v:errmsg after startup and after every command.
  def nvim_headless(*cmds)
    check = 'if v:errmsg != "" | cquit | endif'
    args = [check, *cmds.flat_map { [_1, check] }, "qa!"].flat_map { ["-c", _1] }
    sh "nvim", "--headless", *args
  end

  # A forced update reports per-plugin failures only in nvim-pack.log, so
  # print and check what this run appended.
  def nvim_pack_update(*args)
    log_dir = IO.popen(%w[nvim --headless --clean -c] + ['lua io.write(vim.fn.stdpath("log"))', "-c", "qa!"], &:read)
    raise "couldn't find Neovim's log directory" unless $?.success? && !log_dir.empty?
    log = File.join(log_dir, "nvim-pack.log")
    offset = File.exist?(log) ? File.size(log) : 0

    nvim_headless(["packupdate!", *args].join(" "))

    report = File.exist?(log) ? File.read(log, nil, offset) : ""
    puts report
    raise "some plugins failed to update; see #{log}" if report.match?(/^# Error/)
  end

  # Runs in its own session: an updated nvim-treesitter has to be loaded fresh
  # to install the parser revisions it pins.
  def nvim_treesitter_update
    nvim_headless('lua require("nvim-treesitter").update():wait(300000)')
  end

  desc "Compile Fennel edits made outside Neovim, such as to plugins.fnl"
  task :sync do
    out = IO.popen(["nvim", "--headless", "-c", "Hotpot sync context=#{File.expand_path("~/.config/nvim")}", "-c", "qa!"],
                   err: [:child, :out], &:read)
    puts out
    # Hotpot exits 0 even when compilation fails.
    raise "Hotpot sync failed" if out.include?("compilation errors")
  end

  desc "Update Neovim plugins and nvim-pack-lock.json"
  task update: :sync do
    nvim_pack_update
    nvim_treesitter_update
  end

  desc "Check out the plugin revisions in nvim-pack-lock.json"
  task restore: :sync do
    nvim_pack_update("++lockfile")
    nvim_treesitter_update
  end

  desc "Delete plugins the config no longer adds"
  task clean: :sync do
    # :packdel ++all errors when there's nothing to remove.
    nvim_headless(<<~LUA.tr("\n", " "))
      lua local names = vim.iter(vim.pack.get(nil, { info = false }))
        :filter(function(p) return not p.active end)
        :map(function(p) return p.spec.name end)
        :totable()
      if #names == 0 then print("Nothing to remove") else vim.pack.del(names) end
    LUA
  end
end

namespace :pave do
  PATHS = %w[
    Downloads/
  ]

  desc "Backup files for paving"
  task :backup, [:to_dir] do |t, args|
    to_dir = args[:to_dir]

    PATHS.each do |path|
      from = File.expand_path("~/#{path}")
      to = File.expand_path("#{to_dir}/#{path}")

      mkdir_p to.pathmap("%d")
      sh *%W[ rsync --archive --delete --verbose #{from} #{to} ]
    end
  end

  desc "Restore files for paving"
  task :restore, [:from_dir] do |t, args|
    from_dir = args[:from_dir]

    PATHS.each do |path|
      from = File.expand_path("#{from_dir}/#{path}")
      to = File.expand_path("~/#{path}")

      mkdir_p to.pathmap("%d")
      sh *%W[ rsync --archive --delete --verbose #{from} #{to} ]
    end
  end
end

namespace :init do
  desc "Set up local neovim overrides"
  task "local-nvim", [:dir] do |t, args|
    dir = File.expand_path(args.fetch(:dir))

    File.write(File.join(dir, ".vimrc.local"), <<~VIMRC_LOCAL)
      lua << EOF
        package.path = "./.dev.local/?.fnl;" .. package.path
        require("vimrc")
      EOF
    VIMRC_LOCAL

    mkdir_p File.join(dir, ".dev.local")

    File.write(File.join(dir, ".dev.local", "vimrc.fnl"), <<~VIMRC_FNL)
      (local {: setup-lsp} (require :lsp))
      ;; (setup-lsp :ruby_ls)
    VIMRC_FNL
  end
end
