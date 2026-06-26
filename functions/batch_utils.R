
split_batches <- function(x, size){
split(x, ceiling(seq_along(x)/size))
}
