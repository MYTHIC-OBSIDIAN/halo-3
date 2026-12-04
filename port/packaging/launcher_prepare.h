// Windowless setup receives an extracted base disc from RecompLauncher. Prepare a
// changed Mythic selection in a fresh directory, then publish it together with
// the shader pack using the setup worker's existing directory transaction.
#ifdef _WIN32
typedef wchar_t setup_char;
#define SETUP_TEXT(s) L##s
#define setup_len wcslen
#define setup_copy wcscpy
#define setup_cmp wcscmp
#define setup_open _wfopen
#else
typedef char setup_char;
#define SETUP_TEXT(s) s
#define setup_len strlen
#define setup_copy strcpy
#define setup_cmp strcmp
#define setup_open fopen
#endif

// Bump when the prepare outputs change independently of the shader ABI.
#define SETUP_VERSION SETUP_TEXT("1")

static int prepared_version_current(void) {
    setup_char path[PATH_CAP], version[16];
    if (!join_path(path, PATH_CAP, g_cfg.data_dir, SETUP_TEXT("setup.ready"))) return 0;
    read_small_text_file(path, version, 16);
    return setup_cmp(version, SETUP_VERSION) == 0;
}

static int set_setup_dlc_root(const setup_char *path) {
#ifdef _WIN32
    return SetEnvironmentVariableW(L"HALO3_DLC", path);
#else
    return setenv("HALO3_DLC", path, 1) == 0;
#endif
}

// A local cache stamp, not a disc verification hash. Include the selected path
// so switching between two dumps with the same size/date still imports the pick.
static int dlc_source_stamp(const setup_char *root, const setup_char *source, int write_stamp) {
    setup_char path[PATH_CAP], saved[PATH_CAP];
    if (!join_path(path, PATH_CAP, root, SETUP_TEXT("source"))) return 0;
#ifdef _WIN32
    WIN32_FILE_ATTRIBUTE_DATA st;
    if (!GetFileAttributesExW(source, GetFileExInfoStandard, &st)) return 0;
    uint32_t identity[] = { st.nFileSizeHigh, st.nFileSizeLow, st.ftLastWriteTime.dwHighDateTime,
                            st.ftLastWriteTime.dwLowDateTime };
#else
    struct stat st;
    if (stat(source, &st) != 0) return 0;
    int64_t identity[] = { st.st_size, st.st_mtim.tv_sec, st.st_mtim.tv_nsec };
#endif
    FILE *f = setup_open(path, write_stamp ? SETUP_TEXT("wb") : SETUP_TEXT("rb"));
    if (!f) return 0;
    size_t bytes = (setup_len(source) + 1) * sizeof(*source);
    unsigned char previous[sizeof(identity)];
    int ok;
    if (write_stamp) {
        ok = fwrite(identity, 1, sizeof(identity), f) == sizeof(identity) &&
             fwrite(source, 1, bytes, f) == bytes;
    } else {
        ok = fread(previous, 1, sizeof(previous), f) == sizeof(previous) &&
             memcmp(identity, previous, sizeof(previous)) == 0 &&
             fread(saved, 1, bytes, f) == bytes && memcmp(saved, source, bytes) == 0;
    }
    return fclose(f) == 0 && ok;
}

static int prepare_dlc_selection(setup_char *dlc_root, setup_char *dest, setup_char *stage, setup_char *backup) {
    if (!join_path(dest, PATH_CAP, g_cfg.data_dir, SETUP_TEXT("launcher-dlc"))) return 0;
    if (!join_path(backup, PATH_CAP, g_cfg.data_dir, SETUP_TEXT("launcher-dlc.bak"))) return 0;
    // The setup lock is held. Recover a directory swap interrupted between renames.
    if (dir_exists(backup)) {
        if (dir_exists(dest)) remove_disc_tree(backup, 32);
        else if (!move_setup_path(backup, dest)) return 0;
    }
    setup_copy(dlc_root, dest);
    if (!set_setup_dlc_root(dest)) return 0;
    int selected = g_cfg.odst_dlc_src[0] != 0;
    setup_char previous[PATH_CAP];
    if (!join_path(previous, PATH_CAP, dest, SETUP_TEXT("odst_mythic"))) return 0;
    if (selected && check_odst_dlc_installed() && dlc_source_stamp(dest, g_cfg.odst_dlc_src, 0)) {
        g_cfg.odst_dlc_src[0] = 0;
    } else if (selected || dir_exists(previous)) {
        setup_char tmp[PATH_CAP];
        if (!join_path(tmp, PATH_CAP, g_cfg.data_dir, SETUP_TEXT("launcher-dlc.tmp"))) return 0;
        remove_disc_tree(tmp, 32);
#ifdef _WIN32
        if (!CreateDirectoryW(tmp, NULL)) return 0;
#else
        if (mkdir(tmp, 0755) != 0) return 0;
#endif
        setup_copy(stage, tmp);
        setup_copy(dlc_root, tmp);
        if (!set_setup_dlc_root(tmp) || (selected && !dlc_source_stamp(tmp, g_cfg.odst_dlc_src, 1))) return 0;
        g_cfg.rebuild_shaders = 1;
    }
    return 1;
}
