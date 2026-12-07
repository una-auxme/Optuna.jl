#
# Copyright (c) 2026 Julian Trommer, Valentin Höpfner, Andreas Hofmann, Josef Kircher, Tobias Thummerer, and contributors
# Licensed under the MIT license. See LICENSE file in the project root for details.
#
# Portions of this file's API documentation and interface descriptions are
# adapted from Optuna.
# Copyright (c) 2018 Preferred Networks, Inc.
# Licensed under the MIT license. See THIRD_PARTY_NOTICES.md in the project root for details.
#

using JLD2

"""
    FileSystemArtifactStore(
        path::String
    ) <: BaseArtifactStore

Struct for a file system based artifact store.
For further information see the [FileSystemArtifactStore](https://optuna.readthedocs.io/en/stable/reference/artifacts.html#optuna.artifacts.FileSystemArtifactStore) in the Optuna python documentation.

## Arguments
- `path::String`: Path to the directory where artifacts are stored.
"""
struct FileSystemArtifactStore <: BaseArtifactStore
    artifact_store::Any
    path::String

    function FileSystemArtifactStore(path::String)
        mkpath(abspath(path))

        artifact_store = optuna.artifacts.FileSystemArtifactStore(abspath(path))
        return new(artifact_store, abspath(path))
    end
end

"""
    ArtifactMeta

Struct containing metadata for an artifact.
For further information see the [ArtifactMeta](https://optuna.readthedocs.io/en/stable/reference/artifacts.html#optuna.artifacts.ArtifactMeta) in the Optuna python documentation.
"""
struct ArtifactMeta
    artifact_id::String
    mimetype::String
    encoding::Union{String,Nothing}
end

"""
    upload_artifact(
        study::Study,
        trial::Trial,
        data::Dict
    )

Upload an artifact for a given trial in the study. The artifact is a .jld2 file containing the provided data.
For further information see the [upload_artifact](https://optuna.readthedocs.io/en/stable/reference/artifacts.html#optuna.artifacts.upload_artifact) in the Optuna python documentation.

## Arguments
- `study::Study`: The study to upload the artifact to. (see [`Study`](@ref))
- `trial::Trial`: The trial to associate the artifact with. (see [`Trial`](@ref))
- `data::Dict`: The data to be stored as an artifact.

## Returns
- `String`: The uploaded artifact ID.
"""
function upload_artifact(study::Study, trial::Trial{false}, data::Dict)
    artifact_file = joinpath(study.artifact_store.path, "artifact.jld2")

    JLD2.save(artifact_file, data)
    try
        artifact_id = optuna.artifacts.upload_artifact(;
            artifact_store=study.artifact_store.artifact_store,
            file_path=artifact_file,
            study_or_trial=trial.trial,
            storage=study.storage.storage,
        )
        return pyconvert(String, artifact_id)
    finally
        rm(artifact_file; force=true)
    end
end
function upload_artifact(study::Study, trial::Trial{true}, data::Dict)
    artifact_file = joinpath(study.artifact_store.path, "artifact.jld2")

    thread_safe() do
        JLD2.save(artifact_file, data)
        try
            artifact_id = optuna.artifacts.upload_artifact(;
                artifact_store=study.artifact_store.artifact_store,
                file_path=artifact_file,
                study_or_trial=trial.trial,
                storage=study.storage.storage,
            )
            return pyconvert(String, artifact_id)
        finally
            rm(artifact_file; force=true)
        end
    end
end

"""
    get_all_artifact_meta(
        study::Study
    )

Get all artifact metadata for all trials in the given study.
For further information see the [get_all_artifact_meta](https://optuna.readthedocs.io/en/stable/reference/artifacts.html#optuna.artifacts.get_all_artifact_meta) in the Optuna python documentation.

## Arguments
- `study::Study`: The study to get the artifact metadata from. (see [`Study`](@ref))

## Returns
- `Vector{ArtifactMeta}`: List of artifact metadata of all artifacts in the study.
"""
function get_all_artifact_meta(study::Study)
    artifact_metas = ArtifactMeta[]
    for trial in study.study.trials
        append!(artifact_metas, get_all_artifact_meta(study, trial))
    end
    return artifact_metas
end

"""
    get_all_artifact_meta(
        study::Study,
        trial
    )

Get all artifact metadata for the trial in the given study.
For further information see the [get_all_artifact_meta](https://optuna.readthedocs.io/en/stable/reference/artifacts.html#optuna.artifacts.get_all_artifact_meta) in the Optuna python documentation.

## Arguments
- `study::Study`: The study to get the artifact metadata from. (see [`Study`](@ref))
- `trial`: The Julia `Trial` or Python Optuna trial to get the artifact metadata from.

## Returns
- `Vector{ArtifactMeta}`: List of artifact metadata of the given trial.
"""
function get_all_artifact_meta(study::Study, trial::Trial{false})
    return get_all_artifact_meta(study, trial.trial)
end
function get_all_artifact_meta(study::Study, trial::Trial{true})
    thread_safe() do
        return get_all_artifact_meta(study, trial.trial)
    end
end
function get_all_artifact_meta(study::Study, trial)
    artifact_metas = optuna.artifacts.get_all_artifact_meta(
        trial; storage=study.storage.storage
    )
    return [
        ArtifactMeta(
            pyconvert(String, am.artifact_id),
            pyconvert(String, am.mimetype),
            if pyconvert(Bool, am.encoding != PythonCall.pybuiltins.None)
                pyconvert(String, am.encoding)
            else
                nothing
            end,
        ) for am in artifact_metas
    ]
end

"""
    download_artifact(
        study::Study,
        artifact_id::String,
        file_path::String
    )

Download an artifact from a given study identified by its artifact_id and the file_path where it should be stored.
For further information see the [download_artifact](https://optuna.readthedocs.io/en/stable/reference/artifacts.html#optuna.artifacts.download_artifact) in the Optuna python documentation.

## Arguments
- `study::Study`: The study to download the artifact from. (see [`Study`](@ref))
- `artifact_id::String`: The ID of the artifact to download.
- `file_path::String`: The exact file path where the downloaded artifact should be stored.
"""
function download_artifact(study::Study, artifact_id::String, file_path::String)
    return optuna.artifacts.download_artifact(;
        artifact_store=study.artifact_store.artifact_store,
        artifact_id=artifact_id,
        file_path=abspath(file_path),
    )
end
