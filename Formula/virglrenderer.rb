require_relative "../lib/hermetic_venv"

# Formula for virglrenderer with Venus support.
# Uses miles.buckton fork which includes the Venus macOS/HVF fixes and DRM Darwin patches.
class Virglrenderer < Formula
  include HermeticVenv

  desc "VirGL virtual OpenGL renderer"
  homepage "https://gitlab.freedesktop.org/miles.buckton/virglrenderer"

  url "https://gitlab.freedesktop.org/miles.buckton/virglrenderer.git",
      branch: "main"
  version "main"
  # libdxmt-native (bundled below for Neptune) is LGPL-2.1-or-later and
  # directx-native is Apache-2.0.
  license all_of: ["MIT", "LGPL-2.1-or-later", "Apache-2.0"]

  bottle do
    root_url "https://github.com/milesbuckton/homebrew-qemu-virgl/releases/download/latest"
    sha256 arm64_golden_gate: "85d82450789d184ed732be748eb49ddd4fdb29b296dfe47b62dd97050cac1096"
  end

  keg_only "it shadows the core virglrenderer formula"

  depends_on "cmake" => :build
  # epoll-shim is statically linked — otool -L on the installed dylib shows no
  # libepoll-shim dependency, and the bottle loads on machines without it
  # installed. It is correctly build-only; do not "fix" it into a runtime dep.
  depends_on "epoll-shim" => :build
  depends_on "libyaml" => :build
  # DXMT's shader converter (airconv) links LLVM 15 statically -- exactly that
  # major version -- plus zstd's static archive; nothing of either is loaded
  # at runtime.
  depends_on "llvm@15" => :build
  depends_on "meson" => :build
  depends_on "ninja" => :build
  depends_on "pkg-config" => :build
  # Keep in lockstep with HermeticVenv::PYTHON; style.yml's lockstep check
  # enforces it (a drift would otherwise surface 30 minutes into a publish).
  depends_on "python@3.15" => :build
  # spice-protocol is headers + a .pc file only (no library), needed at compile
  # time for the venus host path; core's qemu formula likewise marks it :build.
  depends_on "spice-protocol" => :build
  depends_on "vulkan-headers" => :build
  # DXMT compiles its Metal shaders with `xcrun metal`, which only Xcode (and
  # its Metal toolchain component) provides. Pouring the bottle needs neither.
  depends_on xcode: :build
  depends_on "zstd" => :build
  # Metal/venus on Apple Silicon only; refuse Linux Homebrew cleanly.
  depends_on :macos
  depends_on "milesbuckton/qemu-virgl/libangle"
  depends_on "milesbuckton/qemu-virgl/libepoxy-angle"
  depends_on "molten-vk"
  depends_on "vulkan-loader"

  # KosmicKrisp is the second host Vulkan driver behind Venus (MoltenVK stays
  # the default). Pulled in wherever it can run, so --host-vulkan-driver
  # kosmickrisp never fails for a missing install; it needs macOS 26+.
  on_tahoe :or_newer do
    depends_on "milesbuckton/qemu-virgl/kosmickrisp"
  end

  # Meson subproject of the build. The wrap file in the fork pins v1.1.3
  # (directory venus-protocol-1.1.3) and meson's "subprojects download" caches
  # the tarball without extracting it, so it is staged manually in `install`
  # below. Declared here as a resource rather than cloned at install time so
  # the build is hermetic and the revision is pinned.
  #
  # No `using: :git`: the `.git` suffix already selects GitDownloadStrategy, and
  # `brew audit` flags the explicit form as redundant.
  resource "venus-protocol" do
    url "https://gitlab.freedesktop.org/virgl/venus-protocol.git",
        revision: "ca19b6358d7cc491bc3e4de76f04c6700876a8fa"
  end

  # Neptune (the D3D11 context type behind viogpu3d's Neptune driver) is built
  # with the same host D3D backend UTM ships: DXMT's native macOS build, a
  # single libdxmt-native.dylib that virgl_render_server's Neptune worker
  # dlopens. Pinned to the commit UTM's scripts/build_dependencies.sh uses.
  # Its submodules (mingw D3D headers, nvapi) come with the git checkout.
  resource "dxmt" do
    url "https://github.com/utmapp/dxmt.git",
        revision: "1fe2e752c98207518a99c9322482f63ebb9f0232"
  end

  # Headers shared by virglrenderer's Neptune context and DXMT (the embedder
  # contract, events and shared memory). Pinned to the revision the fork's
  # subprojects/directx-native.wrap names; DXMT's own wrap pins its parent
  # 7258be1c, which differs only by an optional embedder symbol and carries
  # the same DXN_ABI_VERSION, so both builds share this one copy.
  resource "directx-native" do
    url "https://github.com/osy/directx-native.git",
        revision: "942bd55dc51c06ec6b905bbf64ebab8e913aed43"
  end

  # Build backend for the venv below, pinned and checksummed so `pip install`
  # never has to reach PyPI. `--no-index` makes a missing build requirement a
  # hard error rather than a silent download, so the *transitive* ones are
  # pinned too: wheel needs packaging, and pyyaml's pyproject.toml requires
  # Cython on Python >= 3.13. See HermeticVenv in ../lib/hermetic_venv.rb.
  resource "setuptools" do
    url "https://files.pythonhosted.org/packages/95/9c/c510029fc6ef33a6275cd2c5d3cecd6613dfd6aa401d57c54f1c18852ccf/setuptools-84.0.0-py3-none-any.whl"
    sha256 "51a52592b3b99e102b609654876bd65f19f999935166d1352678931132b0c670"
  end

  resource "wheel" do
    url "https://files.pythonhosted.org/packages/2e/29/69cfbb602cd91690c55d38ba9fe53e6a7e76a6fa647bf38f19c138d25449/wheel-0.48.0-py3-none-any.whl"
    sha256 "3217dcc807155e45db462d7ef2431f5ddda0d7273b700d05a67b271ceb1287ab"
  end

  resource "packaging" do
    url "https://files.pythonhosted.org/packages/63/34/ba1c580383c9eada3711951fef0795c80b829a078d72188184bcab9dd527/packaging-26.3-py3-none-any.whl"
    sha256 "d7193f7c8e4e93f444fde0262bf90af30e16fa0ad0ad44cb553c87339b23cd1c"
  end

  resource "cython" do
    url "https://files.pythonhosted.org/packages/bf/77/67b0b24e45073a699610e50f00c18474ff9b09ea29ecc95083bdf5e60acd/cython-3.3.0-py3-none-any.whl"
    sha256 "9b24b5c8cd536946b62086fcafee6d5509d3f549f72d553d2336af87ffbe0da1"
  end

  resource "pyyaml" do
    url "https://files.pythonhosted.org/packages/54/ed/79a089b6be93607fa5cdaedf301d7dfb23af5f25c398d5ead2525b063e17/pyyaml-6.0.2.tar.gz"
    sha256 "d584d9ec91ad65861cc08d42e834324ef890a082e591037abe114850ff7bbc3e"
  end

  resource "markupsafe" do
    url "https://files.pythonhosted.org/packages/7e/99/7690b6d4034fffd95959cbe0c02de8deb3098cc577c67bb6a24fe5d7caa7/markupsafe-3.0.3.tar.gz"
    sha256 "722695808f4b6457b320fdc131280796bdceb04ab50fe1795cd540799ebe1698"
  end

  resource "mako" do
    url "https://files.pythonhosted.org/packages/2a/12/b5fa2353e2754cd67fb9f83793fa48ff42c213a5da7e719869d2301f6ab8/mako-1.4.1.tar.gz"
    sha256 "d7904710b662996425a21627710c4777c45053146942cf8a7aebf757c92b8c27"
  end

  # Sources and the meson venus-protocol subproject are staged as resources and
  # pip runs against the local wheelhouse; no wrap DB is consulted. Make that
  # offline build explicit.
  deny_network_access!

  def install
    venv_path = buildpath/"venv"
    venv_python = hermetic_venv(venv_path, %w[setuptools wheel packaging cython])

    hermetic_pip_install(venv_python, "pyyaml")
    hermetic_pip_install(venv_python, "markupsafe")
    hermetic_pip_install(venv_python, "mako")

    ENV["PYTHON"] = venv_python
    ENV.prepend_path "PYTHONPATH", venv_site_packages(venv_python)
    # meson's import('python').find_installation('python3', modules: ['mako'])
    # in the venus-protocol subproject resolves 'python3' from PATH, not from
    # ENV["PYTHON"], so the venv bin must lead PATH for the mako check to pass.
    ENV.prepend_path "PATH", venv_path/"bin"

    epoxy = Formula["milesbuckton/qemu-virgl/libepoxy-angle"]
    angle = Formula["milesbuckton/qemu-virgl/libangle"]

    vulkan = Formula["vulkan-loader"]
    spice = Formula["spice-protocol"]
    epoll_shim = Formula["epoll-shim"]
    ENV.prepend_path "PKG_CONFIG_PATH", "#{epoxy.opt_lib}/pkgconfig"
    ENV.prepend_path "PKG_CONFIG_PATH", "#{vulkan.opt_lib}/pkgconfig"
    ENV.append_path "PKG_CONFIG_PATH", "#{spice.opt_share}/pkgconfig"
    ENV.append_path "PKG_CONFIG_PATH", "#{epoll_shim.opt_lib}/pkgconfig"
    ENV.append "LDFLAGS", "-L#{angle.opt_lib}"
    ENV.append "CPPFLAGS", "-I#{angle.opt_include}"

    # meson subprojects download only caches the tarball, it does NOT extract
    # it. Stage the pinned venus-protocol resource into the subprojects dir so
    # the subproject is present before meson setup. The dir name must match
    # the wrap's `directory` field (venus-protocol-1.1.3 at the revision the
    # wrap pins). v1.1.2+ ships include/vulkan/vulkan_metal.h, which
    # src/venus/vkr_metal_helpers.m includes via "venus-protocol/vulkan_metal.h".
    venus_dir = buildpath/"subprojects/venus-protocol-1.1.3"
    venus_dir.mkpath
    resource("venus-protocol").stage do
      venus_dir.install Dir["*"]
    end

    # Meson prefers a staged subproject directory over a download, but only when
    # the directory carries the name the wrap asks for, so a fork branch move
    # that bumps subprojects/venus-protocol.wrap would otherwise silently build
    # against a stale subproject and fail opaquely at meson setup, or not fail
    # at all.
    #
    # The wrap pins the *tag* (v1.1.3) while the resource pins the *commit* that
    # tag resolves to, so compare the resolved tag against the pinned revision
    # rather than the two strings -- they can never be equal. The resource's own
    # git cache keeps .git and tags; the staged copy does not (Dir["*"] below
    # skips dotfiles), so the lookup cannot happen in `venus_dir`.
    wrap_file = buildpath/"subprojects/venus-protocol.wrap"
    unless wrap_file.exist?
      raise "subprojects/venus-protocol.wrap is missing; refusing to stage the venus-protocol " \
            "resource against an unverifiable wrap"
    end

    wrap = wrap_file.read
    wrap_directory = wrap[/^directory\s*=\s*(\S+)/, 1]
    wrap_revision = wrap[/^revision\s*=\s*(\S+)/, 1]
    pinned = resource("venus-protocol").specs[:revision].to_s

    if wrap_directory != venus_dir.basename.to_s
      raise "subprojects/venus-protocol.wrap pins directory #{wrap_directory.inspect} " \
            "but the resource is staged into #{venus_dir.basename.to_s.inspect}"
    end

    cache_dir = resource("venus-protocol").cached_download
    # `rev-parse --verify --quiet` exits 1 without output for a ref that does
    # not exist, which is a legitimate answer here, so the raise from
    # `safe_popen_read` is turned back into the message that names the wrap
    # field at fault rather than surfacing a generic execution failure.
    begin
      resolved = Utils.safe_popen_read("git", "--git-dir", (cache_dir/".git").to_s, "rev-parse",
                                       "--verify", "--quiet",
                                       "#{wrap_revision}^{commit}").chomp
    rescue ErrorDuringExecution
      resolved = ""
    end
    if resolved.empty?
      raise "subprojects/venus-protocol.wrap pins revision #{wrap_revision.inspect}, " \
            "which does not resolve in the resource cache at #{cache_dir}"
    end
    if resolved != pinned
      raise "subprojects/venus-protocol.wrap pins #{wrap_revision.inspect} " \
            "(#{resolved}) but the venus-protocol resource is pinned to #{pinned}"
    end
    ohai "venus-protocol: wrap #{wrap_revision} resolves to the staged revision #{pinned}"

    # Create a venus-protocol -> include/vulkan symlink inside the subproject
    # so the include resolves for Metal helpers (vkr_metal_helpers.m does
    # #include "venus-protocol/vulkan_metal.h"). Must happen before setup.
    link = venus_dir/"venus-protocol"
    link.make_symlink("include/vulkan") unless link.exist?

    # directx-native has no `directory` field, so meson looks for it under the
    # wrap's own name. Refuse to stage a copy the fork's wrap does not pin.
    dxn_wrap = (buildpath/"subprojects/directx-native.wrap").read
    dxn_wrap_revision = dxn_wrap[/^revision\s*=\s*(\S+)/, 1]
    dxn_pinned = resource("directx-native").specs[:revision].to_s
    if dxn_wrap_revision != dxn_pinned
      raise "subprojects/directx-native.wrap pins #{dxn_wrap_revision.inspect} " \
            "but the directx-native resource is pinned to #{dxn_pinned}"
    end
    resource("directx-native").stage(buildpath/"subprojects/directx-native")

    # Host D3D backend for Neptune. Kept in its own prefix under libexec: it
    # is loaded only by virgl_render_server's Neptune worker, never linked.
    dxmt_prefix = libexec/"dxmt"
    resource("dxmt").stage(buildpath/"dxmt")
    resource("directx-native").stage(buildpath/"dxmt/subprojects/directx-native")
    cd "dxmt" do
      system "meson", "setup", "build",
             "--prefix=#{dxmt_prefix}",
             "--libdir=lib",
             "--buildtype=release",
             "-Dnative_llvm_path=#{formula_opt_prefix("llvm@15")}",
             "--wrap-mode=nodownload"
      system "meson", "compile", "-C", "build"
      system "meson", "install", "-C", "build"
    end

    # The renderer dlopens the backend by bare name by default, which dyld
    # does not resolve to a keg. Bake in the absolute opt path instead; the
    # NPT_D3D11/DXGI/D3D12_LIBRARY_PATH variables still override it.
    names_h = buildpath/"src/neptune/npt_library_names.h"
    dxmt_default = '"libdxmt-native.dylib"'
    unless names_h.read.include?(dxmt_default)
      raise "#{names_h} no longer names #{dxmt_default} as the arm64 D3D backend; " \
            "refusing to build Neptune with a backend path that cannot resolve"
    end
    inreplace names_h, dxmt_default, "\"#{opt_libexec}/dxmt/lib/libdxmt-native.dylib\""

    system "meson", "setup", "build",
           "--prefix=#{prefix}",
           "--buildtype=release",
           "-Dplatforms=egl",
           "-Dvenus=true",
           "-Dneptune=true",
           "--pkg-config-path=#{epoxy.opt_lib}/pkgconfig",
           # venus-protocol is staged into subprojects/ above. Refuse to fetch
           # any *other* subproject from the wrap DB, mirroring the offline
           # build `deny_network_access!` enforces: a missing subproject then
           # fails clearly here at setup instead of attempting a download.
           "--wrap-mode=nodownload"

    system "meson", "compile", "-C", "build"
    system "meson", "install", "-C", "build"
  end

  test do
    # `virgl_test_server` has no --help option: an unrecognised flag falls
    # through to virglrenderer's usage banner and exits EXIT_FAILURE, and the
    # banner is spelled "Usage:", so do not drive the test off it. Assert the
    # library loads and initialises instead, and that the test server — which
    # virglrenderer's own test suite drives — is installed.
    assert_path_exists "#{bin}/virgl_test_server"
    assert_path_exists "#{lib}/libvirglrenderer.1.dylib"

    # Neptune: the context is compiled in and its D3D backend is installed
    # where the renderer looks for it, exporting the embedder ABI probe.
    assert_match "Neptune renderer initialized", (lib/"libvirglrenderer.1.dylib").binread
    dxmt = libexec/"dxmt/lib/libdxmt-native.dylib"
    assert_path_exists dxmt
    assert_match "_dxmt_native_abi_version", shell_output("nm -gU #{dxmt}")
    (testpath/"test.c").write <<~EOS
      #include <stdio.h>
      #include <virglrenderer.h>

      int main(void) {
        struct virgl_renderer_callbacks cbs = {0};
        cbs.version = 1;

        /* VIRGL_RENDERER_NO_VIRGL avoids needing an EGL/GL context, so this
           works on a headless runner. */
        if (virgl_renderer_init(NULL, VIRGL_RENDERER_NO_VIRGL, &cbs) != 0) {
          fprintf(stderr, "virgl_renderer_init failed\\n");
          return 1;
        }
        virgl_renderer_poll();
        virgl_renderer_cleanup(NULL);
        printf("virgl_renderer_init: OK\\n");
        return 0;
      }
    EOS

    # -Wl,-rpath keeps the test binary runnable on Homebrew versions that give
    # the installed dylibs an @rpath install name and rely on an rpath to
    # resolve them; current Homebrew uses absolute $(brew --prefix)/opt paths.
    system ENV.cc, "test.c",
           "-I#{include}/virgl",
           "-L#{lib}", "-Wl,-rpath,#{lib}",
           "-lvirglrenderer",
           "-o", "test"
    assert_match "virgl_renderer_init: OK", shell_output("./test")
  end
end
