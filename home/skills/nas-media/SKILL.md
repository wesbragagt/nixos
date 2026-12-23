---
name: nas-media
description: Add, organize, and check movies and TV episodes for Jellyfin on Wall-e's media share under /mnt/walle-media/Movies and /mnt/walle-media/Shows.
---

# Wall-e media

The NixOS `walle-media` feature mounts `192.168.68.70:/volume1/Media` at `/mnt/walle-media`. Access the library as the local user.

1. List the intended library folder to trigger the automount. Use `findmnt -t nfs,nfs4 /mnt/walle-media` to verify the mount before writing. Stop if the mount fails or access is denied.
2. Identify the movie or the show, season, and episode from the supplied files. Check for an existing title folder and follow its naming. For new titles, use the library's underscore style. Include the release year if needed to distinguish titles.
   - Movie example: `Movies/Movie_Title/Movie_Title.mp4`
   - Episode example: `Shows/Show_Title/Season 01/Show_Title S01E03.mkv`. Reuse existing season folders such as `Season_01`. Use Jellyfin's `Season 01` format for new season folders.
   - Use season zero for confirmed specials. Keep the source extension. If the episode number is unclear, ask before assigning one.
3. Copy the supplied video files. Keep matching subtitles and metadata sidecars with their video and preserve existing artwork. Check for the same movie or episode under a different filename before copying. Leave collisions untouched and report them. Skip `@eaDir` and `#recycle`.
4. Verify that each destination file has the same size as its source and report the paths added. Keep the originals.

## Jellyfin

Jellyfin indexes the files on disk and matches them to titles and episode metadata. Use separate Jellyfin libraries of type Movies and Shows for the respective folders. In Jellyfin, select the paths visible to the server or its container. The NixOS mount path is the path used to copy files from this machine.

If a copied title does not appear, check that Jellyfin can read the file and that it is under the correct library path. To check immediately after copying, use the library's **Scan library** action in the Jellyfin dashboard and verify the title and episode in Jellyfin. If the title matches the wrong release, check its year or identify it by a verified metadata provider ID. Report whether the copy and Jellyfin indexing were each verified.

See Jellyfin's [movie naming](https://jellyfin.org/docs/general/server/media/movies/), [TV show naming](https://jellyfin.org/docs/general/server/media/shows/), and [library troubleshooting](https://jellyfin.org/docs/general/administration/troubleshooting/) guides.
