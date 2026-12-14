#!/usr/bin/env bash

list_file=${1}

echo "Fetching GitHub projects..."
gh api --paginate 'user/repos?per_page=100' --jq '.[].full_name' \
  | sed -e 's#^#github.com/#' \
  >> "${list_file}"

echo "Fetching GitLab projects..."
glab api --hostname gitlab.com --paginate 'projects?membership=true&per_page=100' \
  | jq -r '.[].path_with_namespace' \
  | sed -e 's#^#gitlab.com/#' \
  >> "${list_file}"

sort "${list_file}"
