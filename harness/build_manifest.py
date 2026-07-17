#!/usr/bin/env python3
"""Build manifest.json listing every training sample from mip-core/packages.

Each sample records what the harness needs:
  - name, release
  - git URL, branch (optional), subdirectory (optional)
  - remove_dirs / remove_files from source.yaml (used ONLY to mask paths out
    of the comparison, never given to the detector)
  - ground_truth_yaml: path to the channel mip.yaml, or null when the
    mip.yaml lives in the source repo (read from the fetched tree instead)
"""
import json
import os
import sys

import yaml

PACKAGES_DIR = os.path.join(os.path.dirname(__file__), '..', '..',
                            'mip-core', 'packages')
OUT = os.path.join(os.path.dirname(__file__), '..', 'manifest.json')

# Frozen release branches of mip predate the extra_paths convention and can
# never be updated; only main is a training sample.
SKIP = {'mip@0.4.0', 'mip@0.4.1', 'mip@1.0.0', 'mip@1.1.0', 'mip@numbl'}

# Samples whose ground truth lives in a local working checkout rather than
# the (possibly stale) cached clone.
LOCAL_GT = {
    'mip@main': os.path.abspath(os.path.join(
        os.path.dirname(__file__), '..', '..', 'mip', 'mip.yaml')),
}


def main():
    packages_dir = os.path.abspath(PACKAGES_DIR)
    samples = []
    for name in sorted(os.listdir(packages_dir)):
        pkg_dir = os.path.join(packages_dir, name)
        if not os.path.isdir(pkg_dir):
            continue
        for release in sorted(os.listdir(pkg_dir)):
            rel_dir = os.path.join(pkg_dir, release)
            src_yaml = os.path.join(rel_dir, 'source.yaml')
            if not os.path.isfile(src_yaml):
                continue
            with open(src_yaml, encoding='utf-8') as f:
                src = yaml.safe_load(f)['source']
            if 'git' in src:
                source_type, url = 'git', src['git']
            elif 'zip' in src:
                source_type, url = 'zip', src['zip']
            elif 'tarball' in src:
                source_type, url = 'tarball', src['tarball']
            else:
                raise ValueError(f'unknown source type in {src_yaml}')
            sample_id = f'{name}@{release}'
            if sample_id in SKIP:
                continue
            mip_yaml = os.path.join(rel_dir, 'mip.yaml')
            if not os.path.isfile(mip_yaml) and sample_id in LOCAL_GT:
                mip_yaml = LOCAL_GT[sample_id]
            sample = {
                'name': name,
                'release': release,
                'id': sample_id,
                'source_type': source_type,
                'url': url,
                'branch': src.get('branch'),
                'subdirectory': src.get('subdirectory'),
                'remove_dirs': src.get('remove_dirs', []) or [],
                'remove_files': src.get('remove_files', []) or [],
                'ground_truth_yaml': mip_yaml if os.path.isfile(mip_yaml)
                                     else None,
            }
            samples.append(sample)
    samples += fex_samples()
    with open(OUT, 'w', encoding='utf-8') as f:
        json.dump(samples, f, indent=2)
    print(f'{len(samples)} samples -> {OUT}')


def fex_samples():
    """File Exchange packages under auto_paths/fex/<name>/.

    Each holds a source.yaml (the FEX landing URL) and, once authored, the
    ground-truth mip.yaml. The mip.yaml lives in the repo; the downloaded
    source only in the cache.
    """
    fex_dir = os.path.abspath(os.path.join(os.path.dirname(__file__), '..',
                                           'fex'))
    samples = []
    if not os.path.isdir(fex_dir):
        return samples
    for name in sorted(os.listdir(fex_dir)):
        src_yaml = os.path.join(fex_dir, name, 'source.yaml')
        if not os.path.isfile(src_yaml):
            continue
        with open(src_yaml, encoding='utf-8') as f:
            src = yaml.safe_load(f)['source']
        mip_yaml = os.path.join(fex_dir, name, 'mip.yaml')
        samples.append({
            'name': name,
            'release': 'fex',
            'id': f'{name}@fex',
            'source_type': 'fex',
            'url': src['fex'],
            'branch': None,
            'subdirectory': None,
            'remove_dirs': [],
            'remove_files': [],
            'ground_truth_yaml': mip_yaml if os.path.isfile(mip_yaml)
                                 else None,
        })
    return samples


if __name__ == '__main__':
    sys.exit(main())
