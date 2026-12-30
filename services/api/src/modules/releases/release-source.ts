// Where the files of the application are: the releases of the public repository.

export const RELEASE_SOURCE = Symbol('RELEASE_SOURCE');

const REPOSITORY = 'jcroosvelt/GudVib-App';

export interface ReleaseFile {
  name: string;
  size: number;
  /** `sha256:…`, computed by GitHub when the file arrives. */
  digest: string | null;
  url: string;
}

export interface ReleaseSource {
  /** The files of one release; none when it does not exist. */
  files(tag: string): Promise<ReleaseFile[]>;
}

export class GitHubReleases implements ReleaseSource {
  async files(tag: string): Promise<ReleaseFile[]> {
    const address = `https://api.github.com/repos/${REPOSITORY}/releases/tags/${encodeURIComponent(tag)}`;
    const response = await fetch(address, {
      headers: { accept: 'application/vnd.github+json', 'user-agent': 'gudvib-api' },
      signal: AbortSignal.timeout(8000),
    });
    if (response.status === 404) return [];
    if (!response.ok) throw new Error(`GitHub ${response.status}`);
    const release = (await response.json()) as {
      assets?: { name: string; size: number; digest?: string; browser_download_url: string }[];
    };
    return (release.assets ?? [])
      .filter((asset) =>
        asset.browser_download_url.startsWith(
          `https://github.com/${REPOSITORY}/releases/download/`,
        ),
      )
      .map((asset) => ({
        name: asset.name,
        size: asset.size,
        digest: asset.digest ?? null,
        url: asset.browser_download_url,
      }));
  }
}
