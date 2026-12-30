// Where the files of the application are: the releases of the public repository.

export const RELEASE_SOURCE = Symbol('RELEASE_SOURCE');

/** The page where the operator adds a new file. */
export const RELEASE_PAGE = 'https://github.com/jcroosvelt/GudVib-App/releases/new';

const REPOSITORY = 'jcroosvelt/GudVib-App';

export interface ReleaseFile {
  name: string;
  size: number;
  /** `sha256:…`, computed by GitHub when the file arrives. */
  digest: string | null;
  url: string;
}

export interface ReleaseSource {
  /** The files of the latest release; none when there is no release. */
  latest(): Promise<ReleaseFile[]>;
}

export class GitHubReleases implements ReleaseSource {
  async latest(): Promise<ReleaseFile[]> {
    const response = await fetch(`https://api.github.com/repos/${REPOSITORY}/releases/latest`, {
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
